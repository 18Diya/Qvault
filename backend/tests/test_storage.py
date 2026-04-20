import sys
import os
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

import pytest
from fastapi.testclient import TestClient
from main import app
from database.db import Base, engine, SessionLocal
from sqlalchemy.orm import Session
from datetime import datetime, timedelta, timezone

client = TestClient(app)

# Setup and teardown
@pytest.fixture(scope="function")
def db_session():
    Base.metadata.create_all(bind=engine)
    db: Session = SessionLocal()
    yield db
    db.close()
    Base.metadata.drop_all(bind=engine)


def test_one_time_use_entry(db_session):
    # Store an entry marked as one-time-use
    response = client.post("/store", json={
        "encrypted_text": "secret-once",
        "one_time_used": True
    })
    assert response.status_code == 200
    entry_id = response.json()["id"]

    # First retrieve should succeed
    retrieve_response_1 = client.get(f"/retrieve/{entry_id}")
    assert retrieve_response_1.status_code == 200
    assert retrieve_response_1.json()["encrypted_text"] == "secret-once"

    # Second retrieve should fail
    retrieve_response_2 = client.get(f"/retrieve/{entry_id}")
    assert retrieve_response_2.status_code == 400
    assert retrieve_response_2.json()["detail"] == "Entry was already used"


