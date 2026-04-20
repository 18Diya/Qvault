#!/usr/bin/env python3
"""
Migration script to add user tracking columns to encrypted_entries table.
This allows tracking who shared secrets with whom in the regular secret sharing system.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import engine, SessionLocal
from sqlalchemy import text as sql_text
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

def migrate_user_tracking():
    """Add sender_username and receiver_username columns to encrypted_entries table"""
    
    try:
        with engine.begin() as conn:
            logger.info("Starting user tracking migration...")
            
            # Check if columns already exist
            if engine.dialect.name == "postgresql":
                # PostgreSQL version
                result = conn.execute(sql_text("""
                    SELECT column_name 
                    FROM information_schema.columns 
                    WHERE table_name = 'encrypted_entries' 
                    AND column_name IN ('sender_username', 'receiver_username')
                """))
                existing_columns = [row[0] for row in result]
                
                if 'sender_username' not in existing_columns:
                    logger.info("Adding sender_username column...")
                    conn.execute(sql_text("ALTER TABLE encrypted_entries ADD COLUMN sender_username VARCHAR(255)"))
                else:
                    logger.info("sender_username column already exists")
                
                if 'receiver_username' not in existing_columns:
                    logger.info("Adding receiver_username column...")
                    conn.execute(sql_text("ALTER TABLE encrypted_entries ADD COLUMN receiver_username VARCHAR(255)"))
                else:
                    logger.info("receiver_username column already exists")
                
                # Add foreign key constraints if they don't exist
                try:
                    logger.info("Adding foreign key constraints...")
                    conn.execute(sql_text("""
                        DO $$ 
                        BEGIN
                            IF NOT EXISTS (
                                SELECT 1 FROM information_schema.table_constraints 
                                WHERE constraint_name = 'fk_sender_username'
                            ) THEN
                                ALTER TABLE encrypted_entries 
                                ADD CONSTRAINT fk_sender_username 
                                FOREIGN KEY (sender_username) REFERENCES users(username);
                            END IF;
                            
                            IF NOT EXISTS (
                                SELECT 1 FROM information_schema.table_constraints 
                                WHERE constraint_name = 'fk_receiver_username'
                            ) THEN
                                ALTER TABLE encrypted_entries 
                                ADD CONSTRAINT fk_receiver_username 
                                FOREIGN KEY (receiver_username) REFERENCES users(username);
                            END IF;
                        END $$;
                    """))
                except Exception as e:
                    logger.warning(f"Could not add foreign key constraints: {e}")
                
                # Add indexes for better performance
                try:
                    logger.info("Adding indexes...")
                    conn.execute(sql_text("""
                        DO $$ 
                        BEGIN
                            IF NOT EXISTS (
                                SELECT 1 FROM pg_indexes 
                                WHERE indexname = 'idx_encrypted_entries_sender'
                            ) THEN
                                CREATE INDEX idx_encrypted_entries_sender ON encrypted_entries(sender_username);
                            END IF;
                            
                            IF NOT EXISTS (
                                SELECT 1 FROM pg_indexes 
                                WHERE indexname = 'idx_encrypted_entries_receiver'
                            ) THEN
                                CREATE INDEX idx_encrypted_entries_receiver ON encrypted_entries(receiver_username);
                            END IF;
                        END $$;
                    """))
                except Exception as e:
                    logger.warning(f"Could not add indexes: {e}")
                    
            elif engine.dialect.name == "sqlite":
                # SQLite version
                logger.info("SQLite detected - adding columns...")
                try:
                    conn.execute(sql_text("ALTER TABLE encrypted_entries ADD COLUMN sender_username TEXT"))
                    logger.info("Added sender_username column")
                except Exception as e:
                    if "duplicate column name" in str(e).lower():
                        logger.info("sender_username column already exists")
                    else:
                        raise
                
                try:
                    conn.execute(sql_text("ALTER TABLE encrypted_entries ADD COLUMN receiver_username TEXT"))
                    logger.info("Added receiver_username column")
                except Exception as e:
                    if "duplicate column name" in str(e).lower():
                        logger.info("receiver_username column already exists")
                    else:
                        raise
                        
                # SQLite doesn't support adding foreign key constraints to existing tables
                logger.info("SQLite: Foreign key constraints will be enforced by application logic")
                
            else:
                logger.error(f"Unsupported database dialect: {engine.dialect.name}")
                return False
            
            logger.info("✅ User tracking migration completed successfully!")
            return True
            
    except Exception as e:
        logger.error(f"❌ Migration failed: {e}")
        return False

def verify_migration():
    """Verify that the migration was successful"""
    try:
        with engine.begin() as conn:
            if engine.dialect.name == "postgresql":
                result = conn.execute(sql_text("""
                    SELECT column_name, data_type 
                    FROM information_schema.columns 
                    WHERE table_name = 'encrypted_entries' 
                    AND column_name IN ('sender_username', 'receiver_username')
                    ORDER BY column_name
                """))
            elif engine.dialect.name == "sqlite":
                result = conn.execute(sql_text("PRAGMA table_info(encrypted_entries)"))
                # Filter for our columns
                all_columns = result.fetchall()
                result = [(col[1], col[2]) for col in all_columns if col[1] in ('sender_username', 'receiver_username')]
            
            columns = result.fetchall() if hasattr(result, 'fetchall') else list(result)
            
            logger.info("Migration verification:")
            for column_name, data_type in columns:
                logger.info(f"  ✅ {column_name}: {data_type}")
            
            if len(columns) == 2:
                logger.info("✅ All user tracking columns are present!")
                return True
            else:
                logger.error(f"❌ Expected 2 columns, found {len(columns)}")
                return False
                
    except Exception as e:
        logger.error(f"❌ Verification failed: {e}")
        return False

if __name__ == "__main__":
    print("🔄 Starting user tracking migration for encrypted_entries table...")
    print("This will add sender_username and receiver_username columns.")
    print()
    
    success = migrate_user_tracking()
    if success:
        print("\n🔍 Verifying migration...")
        verify_migration()
        print("\n✅ Migration completed! You can now track who shares secrets with whom.")
        print("\nNext steps:")
        print("1. Update your application code to use the new columns")
        print("2. Test the secret sharing functionality")
        print("3. Consider updating existing entries if needed")
    else:
        print("\n❌ Migration failed. Please check the logs and try again.")
        sys.exit(1)