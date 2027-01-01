raise RuntimeError("broken on purpose")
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


@app.get('/')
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
