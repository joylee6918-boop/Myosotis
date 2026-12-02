"""One offline verification path. All data is synthetic; network is forbidden."""
import hashlib
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'src'))
from myosotis import recall as memory  # noqa: E402


def ddl(name):
    return (ROOT / 'schemas' / name).read_text(encoding='utf-8')


def fixture():
    return json.loads((ROOT / 'examples/synthetic.json').read_text(encoding='utf-8'))


def populate(db, example):
    db.executescript(ddl('pool.sql'))
    # Portable FTS fixture. Production prefers trigram and has a unicode61 fallback.
    db.execute('CREATE VIRTUAL TABLE episodes_fts USING fts5(content, summary)')
    texts = []
    for index, message in enumerate(example['messages'], 1):
        db.execute('''INSERT INTO messages
            (id,source_kind,source_path,source_record_id,conversation_id,role,text,ts,dedupe_key)
            VALUES(?,?,?,?,?,?,?,?,?)''',
            (index, example['source_kind'], 'synthetic://fixture', message['id'],
             example['conversation_id'], message['role'], message['text'], message['at'],
             message['id']))
        texts.append(f"{message['at']} {message['role']}: {message['text']}")
    content = '\n\n'.join(texts)
    summary = json.dumps(example['historical_summary'], ensure_ascii=False)
    db.execute('''INSERT INTO episodes
        (id,episode_key,source_kind,conversation_id,start_ts,end_ts,message_count,
         char_count,content,summary,created_at) VALUES(1,?,?,?,?,?,?,?,?,?,?)''',
        (example['episode_key'], example['source_kind'], example['conversation_id'],
         example['messages'][0]['at'], example['messages'][-1]['at'], len(texts),
         len(content), content, summary, example['messages'][-1]['at']))
    db.executemany('INSERT INTO episode_messages VALUES(1,?,?)',
                   [(index, index - 1) for index in range(1, len(texts) + 1)])
    db.execute('INSERT INTO episodes_fts(rowid,content,summary) VALUES(1,?,?)', (content, summary))
    db.commit()
    return hashlib.sha256(content.encode()).hexdigest()


class SnapshotTests(unittest.TestCase):
    def test_empty_schemas(self):
        for profile in ('profile-a.sql', 'profile-b.sql'):
            with self.subTest(profile=profile), sqlite3.connect(':memory:') as db:
                db.executescript(ddl('pool.sql'))
                db.executescript(ddl(profile))
                self.assertEqual(db.execute('PRAGMA integrity_check').fetchone()[0], 'ok')
                self.assertEqual(db.execute('SELECT count(*) FROM messages').fetchone()[0], 0)
        for name in ('semantic.sql', 'outbox.sql', 'recall.sql'):
            with self.subTest(schema=name), sqlite3.connect(':memory:') as db:
                db.executescript(ddl(name))
                self.assertEqual(db.execute('PRAGMA integrity_check').fetchone()[0], 'ok')

    def test_plan_contract(self):
        plan = {'need_memory': True, 'queries': ['缓存', '缓存'], 'date_from': '', 'date_to': ''}
        self.assertEqual(memory.valid_plan(plan)['queries'], ['缓存'])
        with self.assertRaises(ValueError):
            memory.valid_plan({**plan, 'date_from': '2000-01-02', 'date_to': '2000-01-01'})
        with self.assertRaises(ValueError):
            memory.valid_plan({**plan, 'need_memory': 'yes'})

    def test_synthetic_recall_and_canonical_revalidation(self):
        example = fixture()
        self.assertIs(example['synthetic'], True)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            pool, config, state = root / 'pool.sqlite3', root / 'config.json', root / 'state.sqlite3'
            with sqlite3.connect(pool) as db:
                fingerprint = populate(db, example)
            # Intentionally invalid credential; no real request can be issued.
            config.write_text(json.dumps({'model': 'example-model', 'api_key': 'synthetic-not-a-credential'}))
            config.chmod(0o600)
            canonical = {m['id']: dict(m) for m in example['messages']}
            calls = []

            def planner(_config, _payload):
                calls.append(1)
                return {'need_memory': True, 'queries': ['缓存', '期限'], 'date_from': '', 'date_to': ''}, {}

            def validate(db, row):
                if hashlib.sha256(row['content'].encode()).hexdigest() != fingerprint:
                    return False
                members = db.execute('''SELECT m.* FROM episode_messages em JOIN messages m
                    ON m.id=em.message_id WHERE em.episode_id=? ORDER BY em.ordinal''', (row['id'],)).fetchall()
                if len(members) != row['message_count']:
                    return False
                return all(m['source_record_id'] in canonical
                           and m['text'] == canonical[m['source_record_id']]['text']
                           and m['role'] == canonical[m['source_record_id']]['role']
                           and m['ts'] == canonical[m['source_record_id']]['at'] for m in members)

            arguments = dict(scope='synthetic-profile-a', turn_id='synthetic-turn-1',
                query='示例缓存期限后来怎么定的？', recent=[], pool_path=pool,
                config_path=config, state_path=state, source_kind=example['source_kind'],
                validate_episode=validate, make_plan=planner)
            with patch('urllib.request.build_opener', side_effect=AssertionError('network forbidden')):
                result = memory.recall(**arguments)
                self.assertEqual((result['status'], result['count']), ('found', 1))
                body = json.loads(result['text'].split('\n')[1])
                candidate = body['candidates'][0]
                self.assertTrue(candidate['original_quotes'])
                self.assertTrue(candidate['historical_summary']['not_current_state'])
                self.assertNotIn('todos', json.loads(candidate['historical_summary']['text']))
                self.assertEqual(candidate['from'], example['messages'][0]['at'])
                self.assertEqual(memory.recall(**arguments)['planner_status'], 'cached')
                # A cached plan must not make old evidence valid after a canonical edit.
                canonical['synthetic-message-3']['text'] = '合成来源已更正，旧投影不得继续使用。'
                self.assertEqual(memory.recall(**arguments)['count'], 0)
            self.assertEqual(len(calls), 1)

    def test_narrative_stable_link_survives_episode_rebuild(self):
        with sqlite3.connect(':memory:') as db:
            example = fixture()
            populate(db, example)
            db.executescript(ddl('profile-a.sql'))
            stamp = example['messages'][-1]['at']
            db.execute('''INSERT INTO narrative_events
                (id,event_key,title,content,created_at,content_updated_at,last_linked_at)
                VALUES(1,'synthetic-event','虚构配置事件','仅合成演示',?,?,?)''', (stamp, stamp, stamp))
            db.execute('''INSERT INTO narrative_event_members
                (event_id,member_kind,member_key,ordinal,linked_at) VALUES(1,'episode',?,0,?)''',
                (example['episode_key'], stamp))
            db.execute('DELETE FROM episodes WHERE id=1')
            self.assertEqual(db.execute('SELECT count(*) FROM episode_messages').fetchone()[0], 0)
            self.assertEqual(db.execute('SELECT member_key FROM narrative_event_members').fetchone()[0], example['episode_key'])
            self.assertEqual(db.execute('SELECT count(*) FROM narrative_events').fetchone()[0], 1)


if __name__ == '__main__':
    unittest.main()
