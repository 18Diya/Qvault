from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from starlette.requests import Request
from starlette.responses import Response
from routes import encrypt, decrypt, storage, qr, auth, access, share, chat, secret_sharing, mfa_key_sharing, secret_sharing_notifications
from database.db import init_db

app = FastAPI(title="QVault Encryption API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ✅ Initialize database
init_db()

# ✅ Include routers
app.include_router(qr.router)
app.include_router(storage.router, prefix="/api/storage", tags=["Storage"])
app.include_router(encrypt.router, prefix="/api/encryption", tags=["Encryption"])
app.include_router(decrypt.router, prefix="/api/decryption", tags=["Decryption"])

# Auth routes available at both /api/auth/* and /auth/* to match frontend
app.include_router(auth.router, prefix="/api/auth", tags=["Authentication"])
app.include_router(auth.router, prefix="/auth", tags=["Authentication"])

app.include_router(access.router)
app.include_router(share.router)
app.include_router(chat.router)
app.include_router(secret_sharing.router)
app.include_router(mfa_key_sharing.router)
app.include_router(secret_sharing_notifications.router)

@app.get("/", tags=["Root"])
def home():
    return {"message": "🔐 Welcome to QVault Encryption API"}
