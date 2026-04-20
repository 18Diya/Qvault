from fastapi.testclient import TestClient
from main import app

client = TestClient(app)

def test_encryption():
    """Test if text is encrypted successfully."""
    response = client.post("/api/encrypt", json={"text": "Hello", "key": "securekey"})
    assert response.status_code == 200
    data = response.json()
    assert "encrypted_text" in data
    assert "qr_code" in data

def test_decryption():
    """Test if encrypted text is decrypted correctly."""
    encrypt_response = client.post("/api/encrypt", json={"text": "Hello", "key": "securekey"})
    encrypted_text = encrypt_response.json()["encrypted_text"]

    decrypt_response = client.post("/api/decrypt", json={"encrypted_text": encrypted_text, "key": "securekey"})
    assert decrypt_response.status_code == 200
    assert decrypt_response.json()["decrypted_text"] == "Hello"

def test_wrong_key():
    """Test decryption fails with a wrong key."""
    encrypt_response = client.post("/api/encrypt", json={"text": "Hello", "key": "securekey"})
    encrypted_text = encrypt_response.json()["encrypted_text"]

    wrong_key_response = client.post("/api/decrypt", json={"encrypted_text": encrypted_text, "key": "wrongkey"})
    assert wrong_key_response.status_code == 400
    assert "Decryption failed" in wrong_key_response.json()["detail"]
