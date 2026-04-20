-- Add user tracking columns to encrypted_entries table
-- This allows tracking who shared secrets with whom

ALTER TABLE encrypted_entries 
ADD COLUMN sender_username VARCHAR(255),
ADD COLUMN receiver_username VARCHAR(255);

-- Add foreign key constraints to link to users table
ALTER TABLE encrypted_entries 
ADD CONSTRAINT fk_sender_username 
FOREIGN KEY (sender_username) REFERENCES users(username);

ALTER TABLE encrypted_entries 
ADD CONSTRAINT fk_receiver_username 
FOREIGN KEY (receiver_username) REFERENCES users(username);

-- Create indexes for better query performance
CREATE INDEX idx_encrypted_entries_sender ON encrypted_entries(sender_username);
CREATE INDEX idx_encrypted_entries_receiver ON encrypted_entries(receiver_username);