#!/usr/bin/env python3
"""
Migration script to add missing columns to mfa_key_shares table.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import engine
from sqlalchemy import text

def migrate_mfa_key_shares():
    """Add missing columns to mfa_key_shares table"""
    print("🔄 Migrating mfa_key_shares table...")
    print("=" * 50)
    
    try:
        with engine.begin() as conn:
            # Check if receiver_username column exists
            result = conn.execute(text("""
                SELECT column_name 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                AND column_name = 'receiver_username'
            """))
            
            if not result.fetchone():
                print("📝 Adding receiver_username column...")
                conn.execute(text("""
                    ALTER TABLE mfa_key_shares 
                    ADD COLUMN receiver_username VARCHAR REFERENCES users(username)
                """))
                print("✅ Added receiver_username column")
            else:
                print("✅ receiver_username column already exists")
            
            # Check if share_metadata column exists
            result = conn.execute(text("""
                SELECT column_name 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                AND column_name = 'share_metadata'
            """))
            
            if not result.fetchone():
                print("📝 Adding share_metadata column...")
                conn.execute(text("""
                    ALTER TABLE mfa_key_shares 
                    ADD COLUMN share_metadata TEXT
                """))
                print("✅ Added share_metadata column")
            else:
                print("✅ share_metadata column already exists")
            
            # Check if expires_at column exists
            result = conn.execute(text("""
                SELECT column_name 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                AND column_name = 'expires_at'
            """))
            
            if not result.fetchone():
                print("📝 Adding expires_at column...")
                conn.execute(text("""
                    ALTER TABLE mfa_key_shares 
                    ADD COLUMN expires_at TIMESTAMP WITH TIME ZONE
                """))
                print("✅ Added expires_at column")
            else:
                print("✅ expires_at column already exists")
            
            # Check if used column exists
            result = conn.execute(text("""
                SELECT column_name 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                AND column_name = 'used'
            """))
            
            if not result.fetchone():
                print("📝 Adding used column...")
                conn.execute(text("""
                    ALTER TABLE mfa_key_shares 
                    ADD COLUMN used BOOLEAN DEFAULT FALSE
                """))
                print("✅ Added used column")
            else:
                print("✅ used column already exists")
        
        print("\n🎉 Migration completed successfully!")
        print("📊 Current table structure:")
        
        # Show current table structure
        with engine.begin() as conn:
            result = conn.execute(text("""
                SELECT column_name, data_type, is_nullable 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                ORDER BY ordinal_position
            """))
            
            for row in result:
                nullable = "NULL" if row.is_nullable == "YES" else "NOT NULL"
                print(f"   {row.column_name}: {row.data_type} ({nullable})")
        
        return True
        
    except Exception as e:
        print(f"❌ Migration failed: {e}")
        return False

if __name__ == "__main__":
    success = migrate_mfa_key_shares()
    sys.exit(0 if success else 1)