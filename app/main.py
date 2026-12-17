
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from app.services import application_exists
import os

app = FastAPI(
    title="Terabits DevOps PoC",
    description="API demonstrativa para gerenciamento de aplicações",
    version="1.0.0"
)


class Application(BaseModel):
    name: str
    repository: str


applications = []


@app.get("/health")
def health_check():
    if os.getenv("SIMULATE_HEALTH_FAILURE") == "true":
        raise HTTPException(
            status_code=500,
            detail="Simulated health check failure"
        )

    return {"status": "healthy"}


@app.post("/applications", status_code=201)
def create_application(application: Application):
    if application_exists(applications, application.name):
        raise HTTPException(
            status_code=409,
            detail="Application already exists"
        )

    new_application = {
        "name": application.name,
        "repository": application.repository
    }

    applications.append(new_application)

    return new_application


@app.get("/applications")
def list_applications():
    return applications
