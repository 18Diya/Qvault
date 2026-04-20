#!/usr/bin/env python3
"""
Test the isolated custom shares endpoint
"""

import requests
import json

def test_isolated_endpoint():
    """Test the isolated endpoint"""
    print("🧪 Testing Isolated Custom Shares Endpoint")
    print("=" * 50)
    
    test_shares = [
        [1, "CsPgb1adJu27JIAupXHI/w=="],
        [2, "WBgOAifjky/ckAHmJEBJIA=="],
        [3, "aa6r2QjJ/5H+A4FeW1DJlQ=="]
    ]
    
    response = requests.post("http://localhost:8001/test-custom",
        json={
            "plaintext": "test message",
            "custom_shares": test_shares,
            "threshold": 2
        }
    )
    
    print(f"Status Code: {response.status_code}")
    print(f"Response: {response.text}")
    
    if response.status_code == 200:
        print("✅ Isolated endpoint works!")
    else:
        print("❌ Isolated endpoint failed")

if __name__ == "__main__":
    test_isolated_endpoint()