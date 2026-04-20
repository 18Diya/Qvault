#!/usr/bin/env python3
"""
Demo script showing how to use the Secret Sharing API endpoints.
This simulates API calls to demonstrate the functionality.
"""

import json
from datetime import datetime, timezone, timedelta

# API base URL (adjust if running on different host/port)
BASE_URL = "http://localhost:8000"

def demo_secret_sharing_api():
    """Demonstrate the secret sharing API functionality."""
    print("🔐 Secret Sharing API Demo")
    print("=" * 50)
    
    # Note: This demo assumes you have authentication set up
    # For simplicity, we'll show the request structure
    
    # 1. Encrypt with Secret Sharing
    print("\n1. 📝 Encrypting with Secret Sharing...")
    
    encrypt_payload = {
        "plaintext": "This is a confidential message that needs secret sharing protection!",
        "threshold": 2,
        "total_shares": 3,
        "expires_at": (datetime.now(timezone.utc) + timedelta(hours=24)).isoformat(),
        "one_time_used": False
    }
    
    print(f"Request payload:")
    print(json.dumps(encrypt_payload, indent=2))
    
    # Simulated response (what you'd get from POST /api/secret-sharing/encrypt)
    encrypt_response = {
        "entry_id": "550e8400-e29b-41d4-a716-446655440000",
        "qr_code": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA...",
        "encrypted_data": "base64_encrypted_data_here",
        "share_info": {
            "share1_location": "local_secure_storage",
            "share2_location": "external_channel", 
            "share3_location": "backup_storage",
            "instructions": "Provide any 2 shares to decrypt. Share 1 is stored locally, Share 2 via external channel, Share 3 as backup."
        },
        "message": "Data encrypted with 2-of-3 secret sharing. Provide any 2 shares to decrypt."
    }
    
    print(f"\nResponse:")
    print(json.dumps(encrypt_response, indent=2))
    
    # 2. Get Share Information
    print("\n2. 📋 Getting Share Information...")
    entry_id = encrypt_response["entry_id"]
    
    # Simulated response (what you'd get from GET /api/secret-sharing/shares/{entry_id})
    shares_response = {
        "entry_id": entry_id,
        "threshold": 2,
        "total_shares": 3,
        "available_shares": 3,
        "shares": {
            "share1": [1, "8eIcB3DxxBXLxYeCoODMYQ=="],
            "share2": [2, "/V0Vda8telUDmthTkO3e2g=="],
            "share3": [3, "+TftpBpm75VEUBLj/xbQsw=="]
        },
        "instructions": "Provide any 2 shares to decrypt the data"
    }
    
    print(f"Shares info for entry {entry_id}:")
    print(json.dumps(shares_response, indent=2))
    
    # 3. Decrypt with Shares
    print("\n3. 🔓 Decrypting with Shares...")
    
    # Use 2 shares (meeting the threshold)
    decrypt_payload = {
        "entry_id": entry_id,
        "shares": [
            [1, "8eIcB3DxxBXLxYeCoODMYQ=="],
            [2, "/V0Vda8telUDmthTkO3e2g=="]
        ]
    }
    
    print(f"Decrypt request:")
    print(json.dumps(decrypt_payload, indent=2))
    
    # Simulated response (what you'd get from POST /api/secret-sharing/decrypt)
    decrypt_response = {
        "plaintext": "This is a confidential message that needs secret sharing protection!",
        "message": "Successfully decrypted using secret sharing",
        "encrypted_text": "base64_encrypted_data_here",
        "qr_code": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA..."
    }
    
    print(f"\nDecrypt response:")
    print(json.dumps(decrypt_response, indent=2))
    
    # 4. Get Entry Status
    print("\n4. 📊 Getting Entry Status...")
    
    # Simulated response (what you'd get from GET /api/secret-sharing/entry/{entry_id}/status)
    status_response = {
        "entry_id": entry_id,
        "created_at": "2024-12-27T10:30:00Z",
        "expires_at": "2024-12-28T10:30:00Z",
        "is_expired": False,
        "one_time_used": False,
        "used": False,
        "threshold": 2,
        "total_shares": 3,
        "metadata": {
            "threshold": 2,
            "total_shares": 3,
            "algorithm": "AES-128-EAX",
            "sharing_scheme": "Shamir"
        }
    }
    
    print(f"Entry status:")
    print(json.dumps(status_response, indent=2))
    
    print("\n" + "=" * 50)
    print("🎉 Secret Sharing API Demo Complete!")
    print("\nKey Features Demonstrated:")
    print("• ✅ Encrypt plaintext with Shamir's Secret Sharing (2-of-3 threshold)")
    print("• ✅ Store shares across different channels (local, external, backup)")
    print("• ✅ Retrieve share information for decryption")
    print("• ✅ Decrypt using minimum threshold of shares")
    print("• ✅ Track entry status and expiration")
    print("• ✅ Generate QR codes for encrypted data and decrypted results")

def show_api_endpoints():
    """Show available API endpoints."""
    print("\n📡 Available Secret Sharing API Endpoints:")
    print("-" * 50)
    
    endpoints = [
        {
            "method": "POST",
            "path": "/api/secret-sharing/encrypt",
            "description": "Encrypt plaintext with secret sharing",
            "auth": "Required"
        },
        {
            "method": "POST", 
            "path": "/api/secret-sharing/decrypt",
            "description": "Decrypt using key shares",
            "auth": "Required"
        },
        {
            "method": "GET",
            "path": "/api/secret-sharing/shares/{entry_id}",
            "description": "Get share information for entry",
            "auth": "Required"
        },
        {
            "method": "GET",
            "path": "/api/secret-sharing/entry/{entry_id}/status", 
            "description": "Get entry status and metadata",
            "auth": "Required"
        }
    ]
    
    for endpoint in endpoints:
        print(f"{endpoint['method']:6} {endpoint['path']}")
        print(f"       {endpoint['description']}")
        print(f"       Auth: {endpoint['auth']}")
        print()

if __name__ == "__main__":
    demo_secret_sharing_api()
    show_api_endpoints()
    
    print("\n💡 To test these endpoints:")
    print("1. Start the FastAPI server: uvicorn main:app --reload")
    print("2. Register/login to get authentication token")
    print("3. Use the token in Authorization header: 'Bearer <token>'")
    print("4. Make requests to the endpoints shown above")
    print("5. Check the interactive docs at: http://localhost:8000/docs")