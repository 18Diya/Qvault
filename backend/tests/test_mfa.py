#!/usr/bin/env python3
"""
Simple test script for MFA functionality
Run this after installing dependencies to test MFA features
"""

import requests
import json
from services.mfa_service import MFAService

# Test MFA Service functions
def test_mfa_service():
    print("Testing MFA Service...")
    
    # Test secret generation
    secret = MFAService.generate_secret()
    print(f"Generated secret: {secret}")
    
    # Test QR code generation
    qr_code = MFAService.generate_qr_code("testuser", secret)
    print(f"QR code generated (length: {len(qr_code)})")
    
    # Test backup codes
    backup_codes = MFAService.generate_backup_codes()
    print(f"Generated backup codes: {backup_codes}")
    
    # Test backup code verification
    codes_json = json.dumps(backup_codes)
    is_valid, updated_codes = MFAService.verify_backup_code(codes_json, backup_codes[0])
    print(f"Backup code verification: {is_valid}")
    print(f"Remaining codes: {len(json.loads(updated_codes))}")

def test_api_endpoints():
    """Test API endpoints (requires running server)"""
    base_url = "http://localhost:8000"
    
    # Test data
    test_user = {
        "username": "testmfa",
        "password": "testpass123"
    }
    
    try:
        # Register user
        response = requests.post(f"{base_url}/auth/register", json=test_user)
        if response.status_code == 200:
            token = response.json()["access_token"]
            headers = {"Authorization": f"Bearer {token}"}
            
            # Check MFA status
            status_response = requests.get(f"{base_url}/auth/mfa/status", headers=headers)
            print(f"MFA Status: {status_response.json()}")
            
            # Setup MFA
            setup_response = requests.post(f"{base_url}/auth/mfa/setup", headers=headers)
            if setup_response.status_code == 200:
                setup_data = setup_response.json()
                print(f"MFA Setup successful. Backup codes: {len(setup_data['backup_codes'])}")
            
        else:
            print(f"Registration failed: {response.text}")
            
    except requests.exceptions.ConnectionError:
        print("Server not running. Start the server with: uvicorn main:app --reload")

if __name__ == "__main__":
    print("=== MFA Implementation Test ===")
    test_mfa_service()
    print("\n=== API Test (requires running server) ===")
    test_api_endpoints()