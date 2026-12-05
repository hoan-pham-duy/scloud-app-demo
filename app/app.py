import os
import uuid
from hmac import compare_digest
from secrets import token_hex
from urllib.parse import urlsplit

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, Response, abort, redirect, render_template_string, request, session, url_for
from werkzeug.middleware.proxy_fix import ProxyFix
from werkzeug.utils import secure_filename

app = Flask(__name__)
app.wsgi_app = ProxyFix(app.wsgi_app, x_prefix=1)
app.config.update(
    SECRET_KEY=os.getenv("UPLOAD_PASSWORD"),
    SESSION_COOKIE_SECURE=True,
    SESSION_COOKIE_SAMESITE="Strict",
)
app.config["MAX_CONTENT_LENGTH"] = int(os.getenv("MAX_UPLOAD_BYTES", 32 * 1024 * 1024))


def config(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise RuntimeError(f"Missing required configuration: {name}")
    return value


def us3_client():
    # US3 implements the S3 API with Signature V4. Path-style addressing avoids
    # guessing the bucket virtual-host domain for a SCloud region.
    endpoint = config("US3_ENDPOINT")
    if urlsplit(endpoint).scheme != "https":
        raise RuntimeError("US3 requires an HTTPS endpoint")
    return boto3.client(
        "s3",
        endpoint_url=endpoint,
        aws_access_key_id=config("US3_ACCESS_KEY"),
        aws_secret_access_key=config("US3_SECRET_KEY"),
        region_name=config("US3_REGION"),
        config=Config(
            signature_version="s3v4",
            s3={"addressing_style": "path"},
            request_checksum_calculation="when_required",
            connect_timeout=5,
            read_timeout=15,
        ),
    )


def bucket() -> str:
    return config("US3_BUCKET")


@app.before_request
def require_demo_login():
    password = app.secret_key
    if not password:
        abort(503, "Upload demo is not configured.")
    auth = request.authorization
    if (
        not auth or auth.type != "basic" or auth.username != "demo"
        or not compare_digest((auth.password or "").encode(), password.encode())
    ):
        return Response("Login required.\n", 401, {"WWW-Authenticate": 'Basic realm="US3 demo"'})


@app.after_request
def prevent_caching(response):
    response.headers["Cache-Control"] = "no-store"
    return response


PAGE = """
<!doctype html>
<title>SCloud US3 upload demo</title>
<style>body{font-family:system-ui;max-width:760px;margin:48px auto;padding:0 16px}li{margin:8px 0}.note{color:#555}</style>
<h1>UHost → US3 upload demo</h1>
<p class=note>Files are uploaded by the Flask backend on UHost to a private US3 bucket.</p>
<form method=post action="{{ url_for('upload') }}" enctype=multipart/form-data>
  <input type=hidden name=csrf_token value="{{ csrf_token }}">
  <input required name=file type=file>
  <button type=submit>Upload to US3</button>
</form>
{% if message %}<p><strong>{{ message }}</strong></p>{% endif %}
<h2>Recent objects</h2>
<ul>
{% for object in objects %}
  <li><a href="{{ url_for('download', key=object.key) }}">{{ object.name }}</a> — {{ object.size }} bytes</li>
{% else %}<li>No uploaded objects yet.</li>{% endfor %}
</ul>
"""


@app.get("/")
def home():
    if "csrf_token" not in session:
        session["csrf_token"] = token_hex(32)
    try:
        response = us3_client().list_objects_v2(Bucket=bucket(), Prefix="uploads/", MaxKeys=20)
        objects = [
            {
                "key": item["Key"],
                "name": item["Key"].removeprefix("uploads/"),
                "size": item["Size"],
            }
            for item in response.get("Contents", [])
        ]
        return render_template_string(
            PAGE, objects=objects, message=request.args.get("message"), csrf_token=session["csrf_token"]
        )
    except (RuntimeError, BotoCoreError, ClientError):
        abort(503, "US3 is currently unavailable.")


@app.post("/upload")
def upload():
    token = session.get("csrf_token")
    if not token or not compare_digest(token.encode(), request.form.get("csrf_token", "").encode()):
        abort(403, "Reload the upload form and try again.")
    uploaded = request.files.get("file")
    if not uploaded or not uploaded.filename:
        abort(400, "Choose a file before uploading.")

    filename = secure_filename(uploaded.filename)
    if not filename:
        abort(400, "The file name is not valid.")

    key = f"uploads/{uuid.uuid4()}-{filename}"
    try:
        us3_client().put_object(
            Bucket=bucket(), Key=key, Body=uploaded.stream,
            ContentType="application/octet-stream", ContentDisposition="attachment",
        )
    except (RuntimeError, BotoCoreError, ClientError):
        abort(502, "US3 upload failed.")

    return redirect(url_for("home", message=f"Uploaded {filename} to US3."))


@app.get("/download/<path:key>")
def download(key: str):
    if not key.startswith("uploads/"):
        abort(404)
    try:
        url = us3_client().generate_presigned_url(
            "get_object",
            Params={"Bucket": bucket(), "Key": key},
            ExpiresIn=600,
        )
    except (RuntimeError, BotoCoreError, ClientError):
        abort(502, "US3 download link failed.")
    return redirect(url)
