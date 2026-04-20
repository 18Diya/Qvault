#!/usr/bin/env python3
"""
Script to help enable MFA for a user through the API.
This will guide you through the MFA setup process.
"""

import requests
import json
import pyotp
import qrcode
from io import BytesIO
import base64
from PIL import Image

def enable_mfa_for_user():
    """Guide user through MFA setup process"""
    print("🔐 MFA Setup Helper")
    print("=" * 40)
    
    # Get user credentials
    username = input("Enter username: ").strip()
    password = input("Enter password: ").strip()
    
    base_url = "http://localhost:8000"
    
    # Step 1: Login to get token
    print("\n📝 Step 1: Logging in...")
    login_response = requests.post(f"{base_url}/login", json={
        "username": username,
        "password": password
    })
    
    if login_response.status_code != 200:
        print(f"❌ Login failed: {login_response.text}")
        return False
    
    token = login_response.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}
    print("✅ Login successful!")
    
    # Step 2: Check current MFA status
    print("\n🔍 Step 2: Checking MFA status...")
    status_response = requests.get(f"{base_url}/auth/mfa/status", headers=headers)
    
    if status_response.status_code == 200:
        status = status_response.json()
        print(f"   MFA Enabled: {status['mfa_enabled']}")
        print(f"   Backup Codes: {status['backup_codes_remaining']}")
        
        if status['mfa_enabled']:
            print("✅ MFA is already enabled for this user!")
            return True
    
    # Step 3: Setup MFA
    print("\n🔧 Step 3: Setting up MFA...")
    setup_response = requests.post(f"{base_url}/auth/mfa/setup", headers=headers)
    
    if setup_response.status_code != 200:
        print(f"❌ MFA setup failed: {setup_response.text}")
        return False
    
    setup_data = setup_response.json()
    secret = setup_data["secret"]
    qr_code_b64 = setup_data["qr_code"]
    backup_codes = setup_data["backup_codes"]
    
    print("✅ MFA setup initiated!")
    print(f"\n📱 TOTP Secret: {secret}")
    print(f"🔑 Backup Codes: {backup_codes}")
    
    # Display QR code
    print("\n📱 QR Code for Google Authenticator:")
    try:
        # Decode and display QR code
        qr_image_data = base64.b64decode(qr_code_b64)
        qr_image = Image.open(BytesIO(qr_image_data))
        qr_image.show()  # This will open the image in default viewer
        print("   QR code opened in image viewer")
    except Exception as e:
        print(f"   Could not display QR code: {e}")
        print(f"   Manual setup string: {secret}")
    
    # Step 4: Generate current TOTP token for verification
    print("\n🔢 Step 4: Generating current TOTP token...")
    totp = pyotp.TOTP(secret)
    current_token = totp.now()
    print(f"   Current TOTP token: {current_token}")
    
    # Option to use generated token or manual entry
    use_generated = input("\nUse generated token? (y/n): ").strip().lower()
    
    if use_generated == 'y':
        verification_token = current_token
    else:
        verification_token = input("Enter TOTP token from your authenticator app: ").strip()
    
    # Step 5: Verify and enable MFA
    print("\n✅ Step 5: Verifying and enabling MFA...")
    verify_response = requests.post(f"{base_url}/auth/mfa/verify", 
                                  headers=headers,
                                  json={"token": verification_token})
    
    if verify_response.status_code != 200:
        print(f"❌ MFA verification failed: {verify_response.text}")
        return False
    
    print("🎉 MFA enabled successfully!")
    
    # Step 6: Final status check
    print("\n🔍 Step 6: Final status check...")
    final_status = requests.get(f"{base_url}/auth/mfa/status", headers=headers)
    if final_status.status_code == 200:
        status = final_status.json()
        print(f"   MFA Enabled: {status['mfa_enabled']}")
        print(f"   Backup Codes: {status['backup_codes_remaining']}")
    
    print("\n📝 Important Notes:")
    print("   - Save your backup codes in a secure location")
    print("   - You can now use MFA key sharing features")
    print("   - Your TOTP secret is:", secret)
    
    return True

if __name__ == "__main__":
    try:
        success = enable_mfa_for_user()
        if success:
            print("\n✅ MFA setup completed successfully!")
        else:
            print("\n❌ MFA setup failed!")
    except KeyboardInterrupt:
        print("\n\n👋 Setup cancelled by user")
    except Exception as e:
        print(f"\n❌ Error: {e}")