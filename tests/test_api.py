
from fastapi.testclient import TestClient
from app.main import app, applications

client = TestClient(app)


def setup_function():
    applications.clear()


def test_health_check():
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "healthy"}


def test_create_application():
    payload = {
        "name": "sistema-exemplo",
        "repository": "https://github.com/exemplo/sistema"
    }

    response = client.post("/applications", json=payload)

    assert response.status_code == 201
    assert response.json()["name"] == "sistema-exemplo"


def test_list_applications():
    payload = {
        "name": "sistema-exemplo",
        "repository": "https://github.com/exemplo/sistema"
    }

    client.post("/applications", json=payload)
    response = client.get("/applications")

    assert response.status_code == 200
    assert len(response.json()) == 1


def test_duplicate_application():
    payload = {
        "name": "sistema-exemplo",
        "repository": "https://github.com/exemplo/sistema"
    }

    client.post("/applications", json=payload)
    response = client.post("/applications", json=payload)

    assert response.status_code == 409
