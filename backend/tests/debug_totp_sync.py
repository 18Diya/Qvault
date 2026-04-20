#!/usr/bin/env python3
"""
Debug script to help with TOTP synchronization issues.
Shows current server time, expected tokens, and helps verify sync.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import get_db, User
import pyotp
import time
from datetime import datetime, timezone

def debug_totp_sync(username: str):
    """Debug TOTP synchronization for a user"""
    print(f"🔍 TOTP Sync Debug for user: {username}")
    print("=" * 60)
    
    # Get database session
    db = next(get_db())
    
    try:
        # Find user
        user = db.query(User).filter(User.username == username).first()
        if not user:
            print(f"❌ User '{username}' not found")
            return False
        
        if not user.mfa_enabled or not user.mfa_secret:
            print(f"❌ MFA not enabled for user '{username}'")
            return False
        
        secret = user.mfa_secret
        totp = pyotp.TOTP(secret)
        
        # Current time info
        current_time = int(time.time())
        current_dt = datetime.now(timezone.utc)
        
        print(f"👤 User: {username}")
        print(f"🔑 TOTP Secret: {secret}")
        print(f"⏰ Server Time: {current_dt.strftime('%Y-%m-%d %H:%M:%S UTC')}")
        print(f"🕐 Unix Timestamp: {current_time}")
        print()
        
        # Current window info
        window_start = (current_time // 30) * 30
        seconds_elapsed = current_time - window_start
        seconds_remaining = 30 - seconds_elapsed
        
        print(f"📊 Current TOTP Window:")
        print(f"   Window starts at: {datetime.fromtimestamp(window_start, timezone.utc).strftime('%H:%M:%S')}")
        print(f"   Seconds elapsed: {seconds_elapsed}")
        print(f"   Seconds remaining: {seconds_remaining}")
        print()
        
        # Show tokens for multiple time windows
        print(f"🔢 TOTP Tokens (30-second windows):")
        for offset in [-2, -1, 0, 1, 2]:
            test_time = current_time + (offset * 30)
            test_token = totp.at(test_time)
            test_dt = datetime.fromtimestamp(test_time, timezone.utc)
            
            status = "CURRENT" if offset == 0 else f"{offset:+d} window"
            if offset == 0:
                print(f"   {test_token} ← {status} (use this one!) - {test_dt.strftime('%H:%M:%S')}")
            else:
                print(f"   {test_token}   {status} ({offset*30:+d}s) - {test_dt.strftime('%H:%M:%S')}")
        
        print()
        print("📱 Troubleshooting:")
        print("   1. Make sure your phone's time is synchronized")
        print("   2. Try the CURRENT token first")
        print("   3. If that fails, try the ±1 window tokens")
        print("   4. Check if your Google Authenticator shows the same current token")
        print()
        
        # Interactive token verification
        while True:
            try:
                user_token = input("Enter token from Google Authenticator (or 'q' to quit): ").strip()
                if user_token.lower() == 'q':
                    break
                
                if len(user_token) != 6 or not user_token.isdigit():
                    print("❌ Token must be 6 digits")
                    continue
                
                # Test the token
                is_valid = totp.verify(user_token, valid_window=2)
                current_expected = totp.now()
                
                print(f"   Your token: {user_token}")
                print(f"   Expected: {current_expected}")
                print(f"   Result: {'✅ VALID' if is_valid else '❌ INVALID'}")
                
                if not is_valid:
                    # Check which window it might match
                    for offset in [-3, -2, -1, 0, 1, 2, 3]:
                        test_time = current_time + (offset * 30)
                        test_token = totp.at(test_time)
                        if test_token == user_token:
                            print(f"   📍 Your token matches window {offset:+d} ({offset*30:+d} seconds)")
                            if abs(offset) > 2:
                                print(f"   ⚠️  Clock sync issue: {abs(offset*30)} seconds off")
                            break
                    else:
                        print("   ❓ Token doesn't match any recent window")
                
                print()
                
            except KeyboardInterrupt:
                break
        
        return True
        
    except Exception as e:
        print(f"❌ Error: {e}")
        return False
    finally:
        db.close()

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python debug_totp_sync.py <username>")
        print("Example: python debug_totp_sync.py akri")
        sys.exit(1)
    
    username = sys.argv[1]
    debug_totp_sync(username)