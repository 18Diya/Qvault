import bcrypt
from jose import jwt, JWTError
from datetime import datetime, timedelta
from fastapi import HTTPException, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
import os
import hashlib

SECRET_KEY = os.getenv("SECRET_KEY", "supersecret")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 30

security = HTTPBearer()

class AuthService:
    @staticmethod
    def _prehash_password(password: str) -> bytes:
        """
        Pre-hash password with SHA256 to overcome bcrypt's 72-byte limit.
        This allows passwords of any length while maintaining security.
        Returns bytes (32 bytes) instead of hex string for bcrypt compatibility.
        """
        return hashlib.sha256(password.encode("utf-8")).digest()
    
    @staticmethod
    def hash_password(password: str) -> str:
        """
        Hash password using bcrypt with SHA256 pre-hashing.
        Returns bcrypt hash as string.
        """
        # Pre-hash with SHA256 to handle passwords longer than 72 bytes
        # SHA256 digest is always 32 bytes, well under bcrypt's 72-byte limit
        prehashed = AuthService._prehash_password(password)
        # Generate bcrypt hash with cost factor 12 (default)
        hashed = bcrypt.hashpw(prehashed, bcrypt.gensalt())
        # Return as string for database storage
        return hashed.decode('utf-8')

    @staticmethod
    def verify_password(plain_password: str, hashed_password: str) -> bool:
        """
        Verify password against bcrypt hash.
        """
        # Pre-hash the plain password the same way before verification
        prehashed = AuthService._prehash_password(plain_password)
        # Convert hashed_password string back to bytes
        hashed_bytes = hashed_password.encode('utf-8')
        # Verify using bcrypt
        return bcrypt.checkpw(prehashed, hashed_bytes)

    @staticmethod
    def create_access_token(data: dict):
        to_encode = data.copy()
        expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
        to_encode.update({"exp": expire})
        return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    
    @staticmethod
    def verify_token(token: str) -> str:
        """Verify JWT token and return username"""
        try:
            payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
            username: str = payload.get("sub")
            if username is None:
                raise HTTPException(status_code=401, detail="Invalid token")
            return username
        except JWTError:
            raise HTTPException(status_code=401, detail="Invalid token")
    
    @staticmethod
    def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)) -> str:
        """Get current user from JWT token"""
        return AuthService.verify_token(credentials.credentials)
