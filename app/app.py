import os, pymysql
from flask import Flask, request, jsonify
from prometheus_flask_exporter import PrometheusMetrics

app = Flask(__name__)
metrics = PrometheusMetrics(app)  # exposes /metrics

def db():
    return pymysql.connect(
        host=os.environ['DB_HOST'], user=os.environ['DB_USER'],
        password=os.environ['DB_PASS'], database=os.environ.get('DB_NAME', 'selfheal'),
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
