#!/usr/bin/env python3
"""
Script to initiate MFA setup for a user - generates QR code for Google Authenticator.
User must complete setup by scanning QR code and verifying with their own token.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import get_db, User
from services.mfa_service import MFAService
import json
import qrcode
from io import BytesIO
import base64

def setup_mfa_for_user(username: str):
    """Setup MFA for a user - generates QR code for scanning"""
    print(f"🔐 MFA Setup for user: {username}")
    print("=" * 50)
    
    # Get database session
    db = next(get_db())
    
    try:
        # Find user
        user = db.query(User).filter(User.username == username).first()
        if not user:
            print(f"❌ User '{username}' not found")
            return False
        
        # Check if MFA is already enabled
        if user.mfa_enabled:
            print(f"✅ MFA is already enabled for user '{username}'")
            return True
        
        # Generate MFA secret and QR code (but don't enable yet)
        secret = MFAService.generate_secret()
        qr_code_b64 = MFAService.generate_qr_code(username, secret)
        backup_codes = MFAService.generate_backup_codes()
        
        # Store secret temporarily (not enabled until verified)
        user.mfa_secret = secret
        user.backup_codes = json.dumps(backup_codes)
        user.mfa_enabled = False  # Will be enabled after verification
        
        db.commit()
        
        print(f"🔧 MFA setup initiated for user '{username}'!")
        print(f"📱 TOTP Secret: {secret}")
        print(f"🔑 Backup Codes: {backup_codes}")
        print()
        print("📱 To complete setup:")
        print("   1. Open Google Authenticator on your phone")
        print("   2. Tap '+' to add a new account")
        print("   3. Choose 'Scan QR code' or 'Enter setup key'")
        print("   4. If scanning: Use the QR code displayed")
        print(f"   5. If manual: Enter account '{username}@QVault' and key '{secret}'")
        print("   6. Use the frontend to verify and enable MFA")
        
        # Save QR code to file for easy access
        try:
            qr_image_data = base64.b64decode(qr_code_b64)
            with open(f"mfa_qr_{username}.png", "wb") as f:
                f.write(qr_image_data)
            print(f"   7. QR code saved as 'mfa_qr_{username}.png'")
        except Exception as e:
            print(f"   Could not save QR code: {e}")
        
        print()
        print("⚠️  IMPORTANT:")
        print("   - MFA is NOT yet enabled - you must verify first")
        print("   - Use the frontend MFA setup to complete the process")
        print("   - Or call the /auth/mfa/verify endpoint with a valid token")
        
        return True
        
    except Exception as e:
        print(f"❌ Error setting up MFA: {e}")
        db.rollback()
        return False
    finally:
        db.close()

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python setup_mfa_for_user.py <username>")
        print("Example: python setup_mfa_for_user.py akri")
        sys.exit(1)
    
    username = sys.argv[1]
    success = setup_mfa_for_user(username)
    sys.exit(0 if success else 1)