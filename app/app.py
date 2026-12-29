import os, pymysql
from flask import Flask, request, jsonify
from prometheus_flask_exporter import PrometheusMetrics

app = Flask(__name__)
metrics = PrometheusMetrics(app)  # exposes /metrics

def db():
    return pymysql.connect(
        host=os.environ['DB_HOST'], user=os.environ['DB_USER'],
        password=os.environ['DB_PASS'], database=os.environ.get('DB_NAME', 'selfheal'),
        ssl_ca=os.environ.get('DB_SSL_CA'), ssl_verify_identity=bool(os.environ.get('DB_SSL_CA')),
        cursorclass=pymysql.cursors.DictCursor, autocommit=True)

@app.get('/health')
def health():
    return {'status': 'ok'}          # used by ALB, no DB call

@app.get('/ready')
def ready():
    with db().cursor() as c:
        c.execute('SELECT 1')
    return {'db': 'ok'}

@app.get('/incidents')
def list_incidents():
    with db().cursor() as c:
        c.execute('SELECT id, title, severity, created_at FROM incidents ORDER BY id DESC LIMIT 50')
        return jsonify(c.fetchall())

@app.post('/incidents')
def add_incident():
    d = request.get_json()
    with db().cursor() as c:
        c.execute('INSERT INTO incidents (title, severity) VALUES (%s, %s)',
                  (d['title'], d.get('severity', 'low')))
    return {'created': True}, 201

PAGE = """<!doctype html>
<title>Incident Tracker</title>
<h1>Incident Tracker</h1>
<form id="f">
  <input id="t" placeholder="Title" required>
  <select id="s"><option>low</option><option>medium</option><option>high</option></select>
  <button>Add</button>
</form>
<ul id="list"></ul>
<script>
async function load() {
  const rows = await (await fetch('/incidents')).json();
  list.replaceChildren(...rows.map(r => {
    const li = document.createElement('li');
    li.textContent = r.severity + ': ' + r.title;
    return li;
  }));
}
f.onsubmit = async e => {
  e.preventDefault();
  await fetch('/incidents', {method: 'POST', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({title: t.value, severity: s.value})});
  t.value = '';
  load();
};
load();
</script>"""

@app.get('/')
def home():
    return app.send_static_file('index.html')
