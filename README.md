# QVault

A secure end-to-end encryption vault with QR code sharing, secret splitting, MFA, and an encrypted chat system. Built with a FastAPI backend and a Flutter web frontend.

---

## Features

- AES encryption/decryption with QR code generation
- User authentication with JWT
- Multi-Factor Authentication (TOTP + backup codes)
- Shamir's Secret Sharing (k-of-n threshold decryption)
- Enhanced multi-channel secret sharing with MFA key sharing
- QR code send/receive between users
- Encrypted in-app chat
- One-time-use encrypted entries
- Secret sharing notifications

---

## Tech Stack

| Layer    | Technology                        |
|----------|-----------------------------------|
| Backend  | Python, FastAPI, SQLAlchemy       |
| Database | PostgreSQL                        |
| Frontend | Flutter (Web)                     |
| Crypto   | PyCryptodome, python-jose, pyotp  |

---

## Project Structure

```
QVault/
├── backend/
│   ├── database/        # DB connection, models, ORM setup
│   ├── models/          # Pydantic schemas
│   ├── routes/          # FastAPI route handlers
│   ├── services/        # Business logic (encryption, MFA, sharing, etc.)
│   ├── tests/           # Unit and integration tests
│   ├── main.py          # App entry point
│   ├── config.py        # Configuration (DB URL, etc.)
│   └── requirements.txt
└── frontend/
    ├── lib/
    │   ├── screens/     # UI screens (auth, encrypt, decrypt, sharing, chat)
    │   ├── services/    # API client, auth storage
    │   └── widgets/     # Reusable UI components
    └── pubspec.yaml
```

---

## Getting Started

### Backend

**Requirements:** Python 3.12+, PostgreSQL

```bash
cd backend
python -m venv venv
venv\Scripts\activate        # Windows
# source venv/bin/activate   # macOS/Linux

pip install -r requirements.txt
```

Update `config.py` with your PostgreSQL connection string:

```python
DATABASE_URL = "postgresql://user:password@localhost/qvault"
```

Start the server:

```bash
uvicorn main:app --reload
```

API docs available at `http://localhost:8000/docs`

---

### Frontend

**Requirements:** Flutter SDK 3.1+

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

---

## Running Tests

```bash
cd backend
pytest tests/
```

---

## Environment Notes

- The `.env` file and `*.db` files are excluded from version control.
- Make sure PostgreSQL is running before starting the backend.
- The frontend connects to `http://localhost:8000` by default (configurable in `lib/services/api_service.dart`).
