#!/usr/bin/env python3
"""
Script to reset/disable MFA for a user so they can set it up fresh.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import get_db, User

def reset_mfa_for_user(username: str):
    """Reset MFA for a user"""
    print(f"🔄 Resetting MFA for user: {username}")
    print("=" * 50)
    
    # Get database session
    db = next(get_db())
    
    try:
        # Find user
        user = db.query(User).filter(User.username == username).first()
        if not user:
            print(f"❌ User '{username}' not found")
            return False
        
        # Reset MFA settings
        user.mfa_enabled = False
        user.mfa_secret = None
        user.backup_codes = None
        
        db.commit()
        
        print(f"✅ MFA reset successfully for user '{username}'!")
        print("   - MFA is now disabled")
        print("   - TOTP secret cleared")
        print("   - Backup codes cleared")
        print()
        print("📱 User can now set up MFA fresh using:")
        print("   1. Frontend MFA setup page")
        print("   2. Or call /auth/mfa/setup endpoint")
        
        return True
        
    except Exception as e:
        print(f"❌ Error resetting MFA: {e}")
        db.rollback()
        return False
    finally:
        db.close()

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python reset_mfa_for_user.py <username>")
        print("Example: python reset_mfa_for_user.py akri")
        sys.exit(1)
    
    username = sys.argv[1]
    success = reset_mfa_for_user(username)
    sys.exit(0 if success else 1)