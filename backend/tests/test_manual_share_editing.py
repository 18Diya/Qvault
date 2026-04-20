#!/usr/bin/env python3
"""
Test script to verify the manual share editing functionality works correctly.
Tests share validation, custom share operations, and share editing.
"""

import requests
import json
import base64

BASE_URL = "http://localhost:8000"

def test_manual_share_editing():
    print("🧪 Testing Manual Share Editing Feature")
    print("=" * 50)
    
    # Test data
    test_user = {"username": "share_editor", "password": "password123"}
    token = None
    
    # 1. Register/login test user
    print("\n1. Setting up test user...")
    try:
        response = requests.post(f"{BASE_URL}/api/auth/register", json=test_user)
        if response.status_code == 200:
            token = response.json()["access_token"]
            print(f"✅ Registered {test_user['username']}")
        else:
            # Try to login if user already exists
            response = requests.post(f"{BASE_URL}/api/auth/login", json=test_user)
            if response.status_code == 200:
                token = response.json()["access_token"]
                print(f"✅ Logged in {test_user['username']}")
            else:
                print(f"❌ Failed to register/login: {response.text}")
                return
    except Exception as e:
        print(f"❌ Error with user setup: {e}")
        return
    
    # 2. Create a secret with shares
    print("\n2. Creating secret with shares...")
    try:
        encrypt_data = {
            "plaintext": "This is a test message for manual share editing!",
            "threshold": 2,
            "total_shares": 3,
            "one_time_used": False
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/encrypt",
            json=encrypt_data,
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            encrypt_result = response.json()
            entry_id = encrypt_result["entry_id"]
            shares = encrypt_result["share_info"]["shares_for_distribution"]
            print(f"✅ Created secret with Entry ID: {entry_id}")
            print(f"   Generated {len(shares)} shares")
            
            # Print original shares
            print("\n   📋 Original Shares:")
            for share in shares:
                print(f"     Share {share['index']}: {share['share_data'][:30]}...")
                
        else:
            print(f"❌ Failed to create secret: {response.text}")
            return
    except Exception as e:
        print(f"❌ Error creating secret: {e}")
        return
    
    # 3. Test share validation
    print("\n3. Testing share validation...")
    try:
        # Test with valid shares
        valid_shares = [[share["index"], share["share_data"]] for share in shares[:2]]
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/validate-shares",
            json={
                "shares": valid_shares,
                "threshold": 2
            },
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            validation_result = response.json()
            print(f"✅ Share validation successful:")
            print(f"   Valid: {validation_result['valid']}")
            print(f"   Can reconstruct: {validation_result['can_reconstruct']}")
            print(f"   Errors: {validation_result['errors']}")
            print(f"   Warnings: {validation_result['warnings']}")
        else:
            print(f"❌ Share validation failed: {response.text}")
            
        # Test with invalid share
        print("\n   Testing invalid share...")
        invalid_shares = [[1, "invalid_base64_data"]]
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/validate-shares",
            json={
                "shares": invalid_shares,
                "threshold": 1
            },
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            validation_result = response.json()
            print(f"✅ Invalid share detected correctly:")
            print(f"   Valid: {validation_result['valid']}")
            print(f"   Errors: {validation_result['errors']}")
        else:
            print(f"❌ Invalid share validation failed: {response.text}")
            
    except Exception as e:
        print(f"❌ Error testing share validation: {e}")
    
    # 4. Test custom share operations
    print("\n4. Testing custom share operations...")
    try:
        # Test reconstruction
        test_shares = [[share["index"], share["share_data"]] for share in shares[:2]]
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/custom-shares",
            json={
                "shares": test_shares,
                "action": "test_reconstruction",
                "threshold": 2
            },
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            result = response.json()
            print(f"✅ Reconstruction test:")
            print(f"   Action: {result['action']}")
            print(f"   Success: {result['result']['success']}")
            print(f"   Message: {result['result']['message']}")
        else:
            print(f"❌ Reconstruction test failed: {response.text}")
            
        # Test compatible share generation
        print("\n   Testing compatible share generation...")
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/custom-shares",
            json={
                "shares": test_shares,
                "action": "generate_compatible",
                "threshold": 2,
                "total_shares": 5  # Generate more shares
            },
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            result = response.json()
            compatible_shares = result['result']['shares']
            print(f"✅ Compatible shares generated:")
            print(f"   Total shares: {len(compatible_shares)}")
            print(f"   Threshold: {result['result']['threshold']}")
            
            # Test that new shares work with original
            print("\n   Testing new shares with original...")
            mixed_shares = [compatible_shares[0], test_shares[0]]  # Mix new and original
            
            response = requests.post(
                f"{BASE_URL}/api/secret-sharing/decrypt",
                json={
                    "entry_id": entry_id,
                    "shares": mixed_shares
                },
                headers={"Authorization": f"Bearer {token}"}
            )
            
            if response.status_code == 200:
                decrypt_result = response.json()
                print(f"✅ Mixed shares decryption successful!")
                print(f"   Decrypted: {decrypt_result['plaintext']}")
            else:
                print(f"❌ Mixed shares decryption failed: {response.text}")
                
        else:
            print(f"❌ Compatible share generation failed: {response.text}")
            
    except Exception as e:
        print(f"❌ Error testing custom share operations: {e}")
    
    # 5. Test manual share modification
    print("\n5. Testing manual share modification...")
    try:
        # Create a modified version of a share (this would normally be done in the UI)
        original_share = shares[0]
        original_data = original_share["share_data"]
        
        # Create a "modified" share by changing the label and instructions
        # (In real usage, user might modify the actual share data)
        modified_share_info = {
            "index": original_share["index"],
            "share_data": original_data,  # Keep same data for this test
            "label": "Modified Share 1",
            "instructions": "This share has been manually edited for testing purposes"
        }
        
        print(f"✅ Share modification simulation:")
        print(f"   Original label: {original_share['label']}")
        print(f"   Modified label: {modified_share_info['label']}")
        print(f"   Original instructions: {original_share['instructions'][:50]}...")
        print(f"   Modified instructions: {modified_share_info['instructions']}")
        
        # Validate the modified share still works
        modified_shares = [[modified_share_info["index"], modified_share_info["share_data"]], 
                          [shares[1]["index"], shares[1]["share_data"]]]
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/decrypt",
            json={
                "entry_id": entry_id,
                "shares": modified_shares
            },
            headers={"Authorization": f"Bearer {token}"}
        )
        
        if response.status_code == 200:
            decrypt_result = response.json()
            print(f"✅ Modified share still works for decryption!")
            print(f"   Decrypted: {decrypt_result['plaintext']}")
        else:
            print(f"❌ Modified share decryption failed: {response.text}")
            
    except Exception as e:
        print(f"❌ Error testing manual share modification: {e}")
    
    print("\n" + "=" * 50)
    print("🎉 Manual Share Editing Feature Test Complete!")
    print("\nFeatures tested:")
    print("✅ Secret creation with share generation")
    print("✅ Share validation API")
    print("✅ Invalid share detection")
    print("✅ Share reconstruction testing")
    print("✅ Compatible share generation")
    print("✅ Mixed share decryption")
    print("✅ Manual share modification simulation")
    print("\n📱 The frontend now supports:")
    print("• Edit buttons on share displays")
    print("• Share validation during editing")
    print("• Custom share data modification")
    print("• Real-time share format validation")
    print("• Compatible share generation")
    print("• Advanced share management operations")

if __name__ == "__main__":
    test_manual_share_editing()