#!/bin/bash
set -euo pipefail
REGION=us-east-1
BASE=/home/ec2-user/fabri_backend
dnf install -y nginx
install -d -m 755 -o ec2-user -g ec2-user "$BASE"
python3 -m venv "$BASE/.venv"
"$BASE/.venv/bin/pip" install --quiet Flask PyMySQL boto3
cat > $BASE/app.py <<'FABRI_APP'
import os
from flask import Flask, jsonify
import pymysql
import boto3
from functools import lru_cache

app = Flask(__name__)

@lru_cache(maxsize=1)
def db_password():
    return boto3.client('secretsmanager', region_name='us-east-1').get_secret_value(SecretId='fabri/rds/password')['SecretString']

@app.route('/api/productos', methods=['GET'])
def obtener_productos():
    try:
        conexion = pymysql.connect(
            host=os.environ['DB_HOST'],
            user=os.environ['DB_USER'],
            password=db_password(),
            database='fabri_web',
            port=3306,
            cursorclass=pymysql.cursors.DictCursor,
            ssl_verify_cert=True,
            ssl_verify_identity=True,
            ssl_ca=os.environ['DB_SSL_CA'],
            connect_timeout=5
        )
        with conexion:
            with conexion.cursor() as cursor:
                cursor.execute(
                    "SELECT id, nombre, descripcion, precio, stock FROM productos"
                )
                productos = cursor.fetchall()
        for producto in productos:
            producto['precio'] = float(producto['precio'])
        return jsonify(productos)
    except Exception:
        app.logger.exception("Error al consultar Amazon RDS")
        return jsonify({"error": "No se pudieron consultar los productos"}), 500

if __name__ == '__main__':
    app.run(host='127.0.0.1', port=5000)
FABRI_APP
cat > /usr/share/nginx/html/index.html <<'FABRI_INDEX'
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Fabri - Web Tier</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
      background: radial-gradient(circle at top, #1e293b 0%, #0f172a 100%);
      color: #f8fafc;
      min-height: 100vh;
      display: flex;
      justify-content: center;
      align-items: center;
      padding: 20px;
    }
    .card {
      background: rgba(30, 41, 59, 0.85);
      backdrop-filter: blur(12px);
      border: 1px solid rgba(255, 255, 255, 0.1);
      border-radius: 16px;
      padding: 40px;
      max-width: 650px;
      width: 100%;
      box-shadow: 0 20px 40px rgba(0, 0, 0, 0.5);
      text-align: center;
    }
    .status-pill {
      display: inline-block;
      padding: 6px 16px;
      border-radius: 9999px;
      font-size: 0.85rem;
      font-weight: 700;
      letter-spacing: 0.05em;
      background: #10b981;
      color: #ffffff;
      margin-bottom: 20px;
    }
    h1 { font-size: 2.2rem; color: #38bdf8; margin-bottom: 12px; }
    p { color: #94a3b8; font-size: 1.05rem; line-height: 1.6; margin-bottom: 24px; }
    .grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 16px;
      text-align: left;
      margin-top: 15px;
    }
    .item {
      background: rgba(15, 23, 42, 0.7);
      padding: 16px;
      border-radius: 10px;
      border: 1px solid #334155;
    }
    .item-title { font-size: 0.75rem; text-transform: uppercase; color: #64748b; font-weight: 700; }
    .item-val { font-size: 1rem; color: #e2e8f0; font-family: monospace; margin-top: 4px; word-break: break-all; }
  </style>
</head>
<body>
  <div class="card">
    <div class="status-pill">&#x2714; EC2 & NGINX OPERACIONAL</div>
    <h1>Fabri Web Infrastructure</h1>
    <p>Arquitectura previa para AWS RDS MySQL desplegada exitosamente mediante Terraform.</p>
    <div class="grid">
      <div class="item">
        <div class="item-title">Instance ID</div>
        <div class="item-val">i-0b03103e92fe3bde4</div>
      </div>
      <div class="item">
        <div class="item-title">Zona de Disponibilidad</div>
        <div class="item-val">us-east-1b</div>
      </div>
      <div class="item">
        <div class="item-title">Security Group</div>
        <div class="item-val">Fabri-SG-WEB</div>
      </div>
      <div class="item">
        <div class="item-title">Destino Base de Datos</div>
        <div class="item-val">Fabri-SG-RDS (3306)</div>
      </div>
    </div>
  </div>
</body>
</html>
FABRI_INDEX
cat > /usr/share/nginx/html/productos.html <<'FABRI_PRODUCTS'
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <title>Productos | JBL TECHNOLOGY</title>
  <style>
    body { font-family: Arial, sans-serif; background: #f0f2f5; display: flex; flex-direction: column; align-items: center; padding: 40px; }
    h1 { color: #0b4f8a; margin-bottom: 25px; }
    .card { background: white; border-radius: 12px; padding: 30px; box-shadow: 0 4px 12px rgba(0,0,0,0.08); width: 85%; max-width: 900px; }
    h2 { color: #222; margin-top: 0; font-size: 20px; }
    table { width: 100%; border-collapse: collapse; margin-top: 15px; }
    th { background-color: #0d6efd; color: white; padding: 12px 14px; text-align: left; }
    td { padding: 12px 14px; border-bottom: 1px solid #e5e7eb; }
    tr:hover { background-color: #f8fafc; }
  </style>
</head>
<body>
  <h1>JBL TECHNOLOGY</h1>
  <div class="card">
    <h2>Catálogo de productos</h2>
    <table>
      <thead>
        <tr>
          <th>ID</th>
          <th>Producto</th>
          <th>Descripción</th>
          <th>Precio (S/)</th>
          <th>Stock</th>
        </tr>
      </thead>
      <tbody id="tabla-body">
        <tr><td colspan="5">Cargando productos...</td></tr>
      </tbody>
    </table>
  </div>

  <script>
    fetch('/api/productos')
      .then(res => {
        if (!res.ok) {
          throw new Error(`HTTP ${res.status}`);
        }
        return res.json();
      })
      .then(data => {
        const tbody = document.getElementById('tabla-body');
        tbody.replaceChildren();
        const fragment = document.createDocumentFragment();
        data.forEach(p => {
          const tr = document.createElement('tr');
          const values = [
            String(p.id),
            String(p.nombre),
            String(p.descripcion),
            Number(p.precio).toFixed(2),
            String(p.stock),
          ];
          values.forEach(value => {
            const td = document.createElement('td');
            td.textContent = value;
            tr.appendChild(td);
          });
          fragment.appendChild(tr);
        });
        tbody.appendChild(fragment);
      })
      .catch(err => {
        console.error(err);
        const tbody = document.getElementById('tabla-body');
        const tr = document.createElement('tr');
        const td = document.createElement('td');
        td.colSpan = 5;
        td.textContent = 'Error al cargar datos.';
        tr.appendChild(td);
        tbody.replaceChildren(tr);
      });
  </script>
</body>
</html>
FABRI_PRODUCTS
curl -fsSL https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem -o "$BASE/rds-ca.pem"
cat > /etc/fabri-backend.env <<'ENV'
DB_HOST=fabri-rds-mysql.civlyhhxlrhd.us-east-1.rds.amazonaws.com
DB_USER=admin
DB_SSL_CA=/home/ec2-user/fabri_backend/rds-ca.pem
ENV
chmod 600 /etc/fabri-backend.env
chown -R ec2-user:ec2-user "$BASE"
TOKEN=$(curl -fsS -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
INSTANCE_ID=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
sed -i "s/i-0b03103e92fe3bde4/$INSTANCE_ID/g; s/us-east-1b/$AZ/g" /usr/share/nginx/html/index.html
cat > /etc/nginx/default.d/fabri-api.conf <<'NGINX'
location /api/ {
    proxy_pass http://127.0.0.1:5000;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
}
NGINX
cat > /etc/systemd/system/fabri-backend.service <<'UNIT'
[Unit]
Description=Fabri backend Flask para RDS
After=network-online.target
Wants=network-online.target
[Service]
Type=simple
User=ec2-user
Group=ec2-user
WorkingDirectory=/home/ec2-user/fabri_backend
EnvironmentFile=/etc/fabri-backend.env
ExecStart=/home/ec2-user/fabri_backend/.venv/bin/python3 /home/ec2-user/fabri_backend/app.py
Restart=on-failure
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
nginx -t
systemctl enable --now fabri-backend.service
systemctl enable --now nginx
curl -fsS -m 20 http://127.0.0.1/api/productos > /var/log/fabri-bootstrap-api.json
