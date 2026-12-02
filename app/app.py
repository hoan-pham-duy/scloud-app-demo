from flask import Flask

app = Flask(__name__)


@app.get("/")
@app.get("")
def home():
    return {
        "service": "terraform-project",
        "platform": "SCloud UHost",
        "delivery": "Terraform via GitHub Actions",
        "status": "ok",
    }
