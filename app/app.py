import os

import pymysql
from flask import Flask, jsonify, request
from prometheus_flask_exporter import PrometheusMetrics

app = Flask(__name__)
metrics = PrometheusMetrics(app)  # exposes /metrics


def db():
    ca = os.environ.get('DB_SSL_CA')  # set on AWS, empty for local testing
    return pymysql.connect(
        host=os.environ['DB_HOST'], user=os.environ['DB_USER'],
        password=os.environ['DB_PASS'], database=os.environ.get('DB_NAME', 'selfheal'),
        ssl_ca=ca, ssl_verify_cert=bool(ca), ssl_verify_identity=bool(ca),
        connect_timeout=5, cursorclass=pymysql.cursors.DictCursor, autocommit=True)


@app.get('PAGE = """<!doctype html><meta charset="utf-8"><title>SelfHeal</title>
<h1>SelfHeal Incident Tracker</h1>
<input id="t" placeholder="Incident title">
<select id="s"><option>low</option><option>medium</option><option>high</option></select>
<button onclick="add()">Add</button>
<ul id="list"></ul>
<script>
async function load() {
  const rows = await (await fetch('/incidents')).json();
  list.replaceChildren(...rows.map(r => {
    const li = document.createElement('li');
    li.textContent = `#${r.id} [${r.severity}] ${r.title}`;
    return li;
  }));
}
async function add() {
  await fetch('/incidents', {method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({title: t.value, severity: s.value})});
  t.value = '';
  load();
}
load();
</script>"""


@app.get('/')
def home():
    return PAGE')
def home():
    return {'app': 'SelfHeal Incident Tracker', 'version': 2}

@app.get('/health')
def health():
    return {'status': 'ok'}  # used by ALB, no DB call


@app.get('/ready')
def ready():
    with db() as conn, conn.cursor() as c:
        c.execute('SELECT 1')
    return {'db': 'ok'}


@app.get('/incidents')
def list_incidents():
    with db() as conn, conn.cursor() as c:
        c.execute('SELECT id, title, severity, created_at FROM incidents ORDER BY id DESC LIMIT 50')
        return jsonify(c.fetchall())


@app.post('/incidents')
def add_incident():
    d = request.get_json(silent=True) or {}
    if not d.get('title'):
        return {'error': 'title is required'}, 400
    with db() as conn, conn.cursor() as c:
        c.execute('INSERT INTO incidents (title, severity) VALUES (%s, %s)',
                  (d['title'], d.get('severity', 'low')))
    return {'created': True}, 201
