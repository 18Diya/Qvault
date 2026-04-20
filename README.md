# QVault

**End-to-End Encrypted Vault with Distributed Secret Sharing and Multi-Factor Authentication**

<img width="1536" height="1024" alt="3b4c4435-b0b1-4045-b41b-90ae1ed8ccfb" src="https://github.com/user-attachments/assets/50bb997a-2cf4-461d-b40c-2a2fccf1d650" />

## Overview

QVault is a full-stack secure storage and communication system designed to protect sensitive data using modern cryptographic techniques and distributed trust mechanisms. It integrates encryption, threshold-based secret sharing, and multi-factor authentication into a unified platform for secure data storage, transfer, and communication.

The system is built with a FastAPI backend and a Flutter web frontend, with PostgreSQL as the persistence layer.

---

## Key Features

* AES-based encryption and decryption for secure data handling
* QR code-based secure data transfer between users
* Shamir’s Secret Sharing (k-of-n threshold scheme) for distributed decryption
* Multi-Factor Authentication using TOTP and backup codes
* JWT-based authentication and session management
* End-to-end encrypted in-app messaging system
* One-time-use encrypted secrets with controlled access
* Secret sharing workflows with notification mechanisms

---

## Research Background

This project is based on a research paper presented at the **International Conference on ICSFT (2026)** and is currently accepted for journal publication.

The work explores a secure multi-channel architecture that combines:

* Threshold cryptography for distributed trust
* MFA-assisted key reconstruction
* QR-based secure transmission
* Encrypted communication channels

This repository contains the working implementation of the proposed system.

---

## Technology Stack

| Layer        | Technology                       |
| ------------ | -------------------------------- |
| Backend      | Python, FastAPI, SQLAlchemy      |
| Database     | PostgreSQL                       |
| Frontend     | Flutter (Web)                    |
| Cryptography | PyCryptodome, python-jose, pyotp |

---

## System Architecture

The system is composed of the following components:

* **Backend (FastAPI):** Handles authentication, encryption logic, secret sharing, and API services
* **Frontend (Flutter Web):** Provides user interfaces for authentication, encryption, sharing, and messaging
* **Database (PostgreSQL):** Stores user data, encrypted metadata, and system state
* **Cryptographic Layer:** Ensures all sensitive data is encrypted before storage or transmission

---

## Project Structure

```
QVault/
├── backend/
│   ├── database/        # Database connection and ORM models
│   ├── models/          # Pydantic schemas
│   ├── routes/          # API route handlers
│   ├── services/        # Core business logic (encryption, MFA, sharing)
│   ├── tests/           # Unit and integration tests
│   ├── main.py          # Application entry point
└── frontend/
    ├── lib/
    │   ├── screens/     # UI screens
    │   ├── services/    # API client and authentication handling
    └── └── widgets      # Reusable UI components
```
---

## Setup and Installation

### Backend

**Requirements:** Python 3.12+, PostgreSQL

```bash
cd backend
python -m venv venv
venv\Scripts\activate        # Windows
# source venv/bin/activate   # macOS/Linux

pip install -r requirements.txt
```

Update the database configuration in `config.py`:

```python
DATABASE_URL = "postgresql://user:password@localhost/qvault"
```

Start the server:

```bash
uvicorn main:app --reload
```

API documentation:
[http://localhost:8000/docs](http://localhost:8000/docs)

---

### Frontend

**Requirements:** Flutter SDK 3.1+

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

---

## Testing

```bash
cd backend
pytest tests/
```

---

## Security Design

* All sensitive data is encrypted prior to storage or transmission
* Secret reconstruction requires multiple independent shares (k-of-n scheme)
* Multi-factor authentication adds an additional verification layer for critical operations using google authenticator
* Stateless authentication is implemented using JWT
* Communication between users is end-to-end encrypted
* One-time secrets enforce controlled access and automatic invalidation

---

## Environment Notes

* `.env` files and database artifacts are excluded from version control
* PostgreSQL must be running before starting the backend
* Frontend connects to `http://localhost:8000` by default (configurable)

---

## Future Work

* Hardware-based authentication (FIDO2 / security keys)
* Secure file storage and vault extensions
* Zero-knowledge architecture enhancements

---

