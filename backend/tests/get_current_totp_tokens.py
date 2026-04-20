#!/usr/bin/env python3
"""
Script to get current TOTP tokens for users with MFA enabled.
This helps with testing the MFA key sharing feature.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import get_db, User
import pyotp
import time

def get_current_tokens():
    """Get current TOTP tokens for all MFA-enabled users"""
    print("🔢 Current TOTP Tokens")
    print("=" * 50)
    
    # Get database session
    db = next(get_db())
    
    try:
        # Find all MFA-enabled users
        users = db.query(User).filter(User.mfa_enabled == True).all()
        
        if not users:
            print("❌ No users with MFA enabled found")
            return
        
        print(f"⏰ Current time: {time.strftime('%Y-%m-%d %H:%M:%S')}")
        print()
        
        for user in users:
            if user.mfa_secret:
                totp = pyotp.TOTP(user.mfa_secret)
                current_token = totp.now()
                
                # Calculate time remaining in current window
                current_time = int(time.time())
                seconds_elapsed = current_time % 30
                seconds_remaining = 30 - seconds_elapsed
                
                print(f"👤 User: {user.username}")
                print(f"   🔑 TOTP Secret: {user.mfa_secret}")
                print(f"   🔢 Current Token: {current_token}")
                print(f"   ⏱️  Valid for: {seconds_remaining} more seconds")
                print()
        
        print("📱 Instructions:")
        print("   1. Use these tokens in the frontend login")
        print("   2. Tokens change every 30 seconds")
        print("   3. For MFA key sharing, use the current tokens")
        
    except Exception as e:
        print(f"❌ Error: {e}")
    finally:
        db.close()

if __name__ == "__main__":
    get_current_tokens()