#!/usr/bin/env python3

import requests
import json
import sys

# Test the one-time use functionality
def test_one_time_use():
    base_url = "http://localhost:8000"
    
    print("Testing one-time use functionality...")
    
    # Step 1: Store encrypted data with one-time use enabled
    store_data = {
        "encrypted_text": "This is a test secret message",
        "password": "test123",
        "one_time_used": True,
        "disguise": False
    }
    
    print("1. Storing encrypted data with one_time_used=True...")
    response = requests.post(f"{base_url}/api/storage/store", json=store_data)
    
    if response.status_code != 200:
        print(f"❌ Failed to store data: {response.status_code} - {response.text}")
        return False
    
    result = response.json()
    entry_id = result["id"]
    print(f"✅ Data stored successfully with ID: {entry_id}")
    
    # Step 2: Retrieve the data for the first time (should work)
    print("2. Retrieving data for the first time...")
    retrieve_data = {"secret_id": entry_id}
    
    response = requests.post(f"{base_url}/api/storage/retrieve", json=retrieve_data)
    
    if response.status_code != 200:
        print(f"❌ Failed to retrieve data: {response.status_code} - {response.text}")
        return False
    
    result = response.json()
    encrypted_text = result["encrypted_text"]
    print(f"✅ Data retrieved successfully: {encrypted_text[:50]}...")
    
    # Step 3: Try to retrieve the data again (should fail)
    print("3. Trying to retrieve data again (should fail)...")
    response = requests.post(f"{base_url}/api/storage/retrieve", json=retrieve_data)
    
    if response.status_code == 400 and "already used" in response.text.lower():
        print("✅ Second retrieval correctly failed - one-time use working!")
        return True
    else:
        print(f"❌ Second retrieval should have failed but got: {response.status_code} - {response.text}")
        return False

if __name__ == "__main__":
    try:
        success = test_one_time_use()
        if success:
            print("\n🎉 One-time use functionality is working correctly!")
            sys.exit(0)
        else:
            print("\n❌ One-time use functionality has issues!")
            sys.exit(1)
    except Exception as e:
        print(f"\n💥 Test failed with exception: {e}")
        sys.exit(1)