from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy import or_, and_, desc, func
from models.schemas import (
    Message, ChatRoom, UserSearch, SendMessageRequest, 
    ChatHistoryResponse, UserListResponse
)
from database.db import get_db, User, Message as DBMessage, ChatRoom as DBChatRoom
from services.auth_service import AuthService
from typing import List
from datetime import datetime, timezone

router = APIRouter(prefix="/chat", tags=["Chat"])

@router.get("/users/search", response_model=UserListResponse)
def search_users(
    query: str,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Search for users by username"""
    if len(query) < 2:
        raise HTTPException(status_code=400, detail="Search query must be at least 2 characters")
    
    # Search for users whose username contains the query (excluding current user)
    users = db.query(User).filter(
        and_(
            User.username != current_user,
            User.username.ilike(f"%{query}%")
        )
    ).limit(10).all()
    
    return UserListResponse(
        users=[UserSearch(username=user.username, id=user.id) for user in users]
    )

@router.post("/send", response_model=Message)
def send_message(
    message: SendMessageRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Send a message to another user"""
    # Check if recipient exists
    recipient = db.query(User).filter(User.username == message.recipient_username).first()
    if not recipient:
        raise HTTPException(status_code=404, detail="Recipient user not found")
    
    # Create message
    db_message = DBMessage(
        sender_username=current_user,
        recipient_username=message.recipient_username,
        content=message.content,
        timestamp=datetime.now(timezone.utc)
    )
    db.add(db_message)
    
    # Update or create chat room
    chat_room = db.query(DBChatRoom).filter(
        or_(
            and_(DBChatRoom.user1_username == current_user, DBChatRoom.user2_username == message.recipient_username),
            and_(DBChatRoom.user1_username == message.recipient_username, DBChatRoom.user2_username == current_user)
        )
    ).first()
    
    if chat_room:
        chat_room.last_message = message.content
        chat_room.last_message_time = datetime.now(timezone.utc)
        chat_room.unread_count += 1
    else:
        chat_room = DBChatRoom(
            user1_username=current_user,
            user2_username=message.recipient_username,
            last_message=message.content,
            last_message_time=datetime.now(timezone.utc),
            unread_count=1
        )
        db.add(chat_room)
    
    db.commit()
    db.refresh(db_message)
    
    return Message(
        id=db_message.id,
        sender_username=db_message.sender_username,
        recipient_username=db_message.recipient_username,
        content=db_message.content,
        timestamp=db_message.timestamp,
        is_read=db_message.is_read
    )

@router.get("/history/{other_username}", response_model=ChatHistoryResponse)
def get_chat_history(
    other_username: str,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db),
    limit: int = 50,
    offset: int = 0
):
    """Get chat history with another user"""
    # Check if other user exists
    other_user = db.query(User).filter(User.username == other_username).first()
    if not other_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    # Get messages between the two users
    messages = db.query(DBMessage).filter(
        or_(
            and_(DBMessage.sender_username == current_user, DBMessage.recipient_username == other_username),
            and_(DBMessage.sender_username == other_username, DBMessage.recipient_username == current_user)
        )
    ).order_by(DBMessage.timestamp.asc()).offset(offset).limit(limit).all()
    
    # Mark messages as read
    unread_messages = db.query(DBMessage).filter(
        and_(
            DBMessage.sender_username == other_username,
            DBMessage.recipient_username == current_user,
            DBMessage.is_read == False
        )
    ).all()
    
    for msg in unread_messages:
        msg.is_read = True
    
    # Update chat room unread count
    chat_room = db.query(DBChatRoom).filter(
        or_(
            and_(DBChatRoom.user1_username == current_user, DBChatRoom.user2_username == other_username),
            and_(DBChatRoom.user1_username == other_username, DBChatRoom.user2_username == current_user)
        )
    ).first()
    
    if chat_room:
        chat_room.unread_count = 0
    
    db.commit()
    
    return ChatHistoryResponse(
        messages=[
            Message(
                id=msg.id,
                sender_username=msg.sender_username,
                recipient_username=msg.recipient_username,
                content=msg.content,
                timestamp=msg.timestamp,
                is_read=msg.is_read
            ) for msg in messages
        ],
        total=len(messages)
    )

@router.get("/rooms", response_model=List[ChatRoom])
def get_chat_rooms(current_user: str = Depends(AuthService.get_current_user), db: Session = Depends(get_db)):
    """Get all chat rooms for the current user"""
    chat_rooms = db.query(DBChatRoom).filter(
        or_(
            DBChatRoom.user1_username == current_user,
            DBChatRoom.user2_username == current_user
        )
    ).order_by(desc(DBChatRoom.last_message_time)).all()
    
    result = []
    for room in chat_rooms:
        other_username = room.user2_username if room.user1_username == current_user else room.user1_username
        # Compute per-room unread for the current user based on messages table
        per_room_unread = db.query(func.count(DBMessage.id)).filter(
            and_(
                DBMessage.recipient_username == current_user,
                DBMessage.sender_username == other_username,
                DBMessage.is_read == False
            )
        ).scalar() or 0

        result.append(
            ChatRoom(
                id=room.id,
                user1_username=room.user1_username,
                user2_username=room.user2_username,
                last_message=room.last_message,
                last_message_time=room.last_message_time,
                unread_count=per_room_unread
            )
        )
    return result

@router.get("/unread-count")
def get_unread_message_count(current_user: str = Depends(AuthService.get_current_user), db: Session = Depends(get_db)):
    """Get total unread message count for the current user"""
    total_unread = db.query(func.count(DBMessage.id)).filter(
        and_(
            DBMessage.recipient_username == current_user,
            DBMessage.is_read == False
        )
    ).scalar() or 0
    
    return {"unread_count": total_unread}

@router.get("/unread-messages")
def get_unread_messages(current_user: str = Depends(AuthService.get_current_user), db: Session = Depends(get_db)):
    """Get all unread messages for the current user with sender information"""
    unread_messages = db.query(DBMessage).filter(
        and_(
            DBMessage.recipient_username == current_user,
            DBMessage.is_read == False
        )
    ).order_by(desc(DBMessage.timestamp)).all()
    
    # Collect sender IDs to include without requiring a separate search on the client
    sender_usernames = {msg.sender_username for msg in unread_messages}
    users = db.query(User).filter(User.username.in_(sender_usernames)).all() if sender_usernames else []
    username_to_id = {user.username: user.id for user in users}

    return [
        {
            "id": msg.id,
            "sender_username": msg.sender_username,
            "sender_id": username_to_id.get(msg.sender_username),
            "content": msg.content,
            "timestamp": msg.timestamp,
            "chat_room_id": None  # Placeholder for future use
        } for msg in unread_messages
    ]
