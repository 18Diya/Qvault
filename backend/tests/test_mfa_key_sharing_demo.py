#!/usr/bin/env python3
"""
Demo script showing the single-token MFA key sharing workflow.
This demonstrates the complete flow from sharing to retrieval.
"""

import requests
import json
import pyotp
import time

def demo_mfa_key_sharing():
    """Demonstrate the MFA key sharing workflow"""
    print("🔐 MFA Key Sharing Demo")
    print("=" * 50)
    
    base_url = "http://localhost:8000"
    
    # User credentials and TOTP secrets (from the setup above)
    sender_username = "akri"
    sender_password = "password"  # Adjust if different
    sender_totp_secret = "CDXOCFPEGS33XIUT2U5A3TK47EZKCWBO"
    
    receiver_username = "chandana"
    receiver_password = "password"  # Adjust if different
    receiver_totp_secret = "U7VZGSGK6DNQSK4NQC5KZY5TGWB4CTOE"
    
    key_to_share = "my-super-secret-api-key-12345"
    
    print(f"👤 Sender: {sender_username}")
    print(f"👤 Receiver: {receiver_username}")
    print(f"🔑 Key to share: {key_to_share}")
    print()
    
    # Step 1: Sender logs in
    print("📝 Step 1: Sender login...")
    sender_login = requests.post(f"{base_url}/auth/login", json={
        "username": sender_username,
        "password": sender_password
    })
    
    if sender_login.status_code != 200:
        print(f"❌ Sender login failed: {sender_login.text}")
        return False
    
    sender_token = sender_login.json()["access_token"]
    sender_headers = {"Authorization": f"Bearer {sender_token}"}
    print("✅ Sender logged in successfully!")
    
    # Step 2: Receiver logs in
    print("\n📝 Step 2: Receiver login...")
    receiver_login = requests.post(f"{base_url}/auth/login", json={
        "username": receiver_username,
        "password": receiver_password
    })
    
    if receiver_login.status_code != 200:
        print(f"❌ Receiver login failed: {receiver_login.text}")
        return False
    
    receiver_token = receiver_login.json()["access_token"]
    receiver_headers = {"Authorization": f"Bearer {receiver_token}"}
    print("✅ Receiver logged in successfully!")
    
    # Step 3: Generate sender's TOTP token
    print("\n🔢 Step 3: Generating sender's TOTP token...")
    sender_totp = pyotp.TOTP(sender_totp_secret)
    sender_current_token = sender_totp.now()
    print(f"   Sender's current TOTP: {sender_current_token}")
    
    # Step 4: Sender shares the key
    print("\n📤 Step 4: Sender shares the key...")
    share_response = requests.post(f"{base_url}/api/mfa-key-sharing/share",
                                 headers=sender_headers,
                                 json={
                                     "key_to_share": key_to_share,
                                     "receiver_username": receiver_username,
                                     "sender_totp_token": sender_current_token
                                 })
    
    if share_response.status_code != 200:
        print(f"❌ Key sharing failed: {share_response.text}")
        return False
    
    share_data = share_response.json()
    entry_id = share_data["entry_id"]
    print("✅ Key shared successfully!")
    print(f"   Entry ID: {entry_id}")
    print(f"   Message: {share_data['message']}")
    
    # Step 5: Wait a moment to simulate time passing
    print("\n⏰ Step 5: Waiting a moment (simulating time passing)...")
    time.sleep(2)
    
    # Step 6: Generate receiver's TOTP token
    print("\n🔢 Step 6: Generating receiver's TOTP token...")
    receiver_totp = pyotp.TOTP(receiver_totp_secret)
    receiver_current_token = receiver_totp.now()
    print(f"   Receiver's current TOTP: {receiver_current_token}")
    
    # Step 7: Receiver retrieves the key
    print("\n📥 Step 7: Receiver retrieves the key...")
    retrieve_response = requests.post(f"{base_url}/api/mfa-key-sharing/retrieve",
                                    headers=receiver_headers,
                                    json={
                                        "entry_id": entry_id,
                                        "receiver_totp_token": receiver_current_token
                                    })
    
    if retrieve_response.status_code != 200:
        print(f"❌ Key retrieval failed: {retrieve_response.text}")
        return False
    
    retrieve_data = retrieve_response.json()
    retrieved_key = retrieve_data["shared_key"]
    
    print("✅ Key retrieved successfully!")
    print(f"   Original key: {key_to_share}")
    print(f"   Retrieved key: {retrieved_key}")
    print(f"   Keys match: {key_to_share == retrieved_key}")
    print(f"   Message: {retrieve_data['message']}")
    
    # Step 8: Verify the workflow
    if key_to_share == retrieved_key:
        print("\n🎉 SUCCESS! Single-token MFA key sharing workflow completed!")
        print("✅ Key was successfully shared and retrieved")
        print("📝 Workflow Summary:")
        print("   1. Sender used their TOTP token to encrypt and share the key")
        print("   2. Receiver used their TOTP token to decrypt and retrieve the key")
        print("   3. No coordination between users was required")
        print("   4. Each user only needed their own MFA token")
        return True
    else:
        print("\n❌ FAILURE! Keys don't match")
        return False

if __name__ == "__main__":
    try:
        success = demo_mfa_key_sharing()
        if success:
            print("\n✅ Demo completed successfully!")
        else:
            print("\n❌ Demo failed!")
    except KeyboardInterrupt:
        print("\n\n👋 Demo cancelled by user")
    except Exception as e:
        print(f"\n❌ Error: {e}")
        import traceback
        traceback.print_exc()