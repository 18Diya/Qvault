from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database.db import get_db, User, Message as DBMessage
from models.schemas import SendSecretSharingNotificationRequest, SecretSharingNotificationResponse
from services.auth_service import AuthService
from datetime import datetime, timezone
import json

router = APIRouter(prefix="/api/secret-sharing-notifications", tags=["Secret Sharing Notifications"])

@router.post("/send", response_model=SecretSharingNotificationResponse)
def send_secret_sharing_notification(
    request: SendSecretSharingNotificationRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Send a secret sharing notification with QR code and Entry ID to another user.
    This creates a special message in the chat system.
    """
    try:
        # Check if recipient exists
        recipient = db.query(User).filter(User.username == request.recipient_username).first()
        if not recipient:
            raise HTTPException(status_code=404, detail="Recipient user not found")
        
        # Create the notification message content
        notification_data = {
            "type": "secret_sharing_notification",
            "entry_id": request.entry_id,
            "qr_code": request.qr_code,
            "sharing_method": request.sharing_method,
            "threshold": request.threshold,
            "total_shares": request.total_shares,
            "message": request.message or f"🔐 {current_user} shared a secret with you using {request.sharing_method}",
            "created_at": datetime.now(timezone.utc).isoformat()
        }
        
        # Create a special message in the chat system
        message_content = f"🔐 SECRET SHARING NOTIFICATION\n\n{notification_data['message']}\n\nEntry ID: {request.entry_id}\n\nMethod: {request.sharing_method}\nThreshold: {request.threshold}/{request.total_shares} shares needed\n\n📱 Tap to view QR code and decrypt"
        
        # Store the full notification data as JSON in a special format
        full_message_content = json.dumps({
            "display_text": message_content,
            "notification_data": notification_data
        })
        
        # Create message in database
        db_message = DBMessage(
            sender_username=current_user,
            recipient_username=request.recipient_username,
            content=full_message_content,
            timestamp=datetime.now(timezone.utc),
            is_read=False
        )
        
        db.add(db_message)
        db.commit()
        db.refresh(db_message)
        
        return SecretSharingNotificationResponse(
            message_id=db_message.id,
            recipient_username=request.recipient_username,
            entry_id=request.entry_id,
            sent_at=db_message.timestamp.isoformat(),
            message="Secret sharing notification sent successfully"
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to send notification: {str(e)}")

@router.get("/received")
def get_received_secret_sharing_notifications(
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Get all secret sharing notifications received by the current user.
    """
    try:
        # Get messages that contain secret sharing notifications
        messages = db.query(DBMessage).filter(
            DBMessage.recipient_username == current_user,
            DBMessage.content.like('%"type": "secret_sharing_notification"%')
        ).order_by(DBMessage.timestamp.desc()).all()
        
        notifications = []
        for message in messages:
            try:
                # Parse the message content
                message_data = json.loads(message.content)
                if "notification_data" in message_data:
                    notification = message_data["notification_data"]
                    notifications.append({
                        "message_id": message.id,
                        "sender_username": message.sender_username,
                        "entry_id": notification["entry_id"],
                        "qr_code": notification["qr_code"],
                        "sharing_method": notification["sharing_method"],
                        "threshold": notification["threshold"],
                        "total_shares": notification["total_shares"],
                        "message": notification["message"],
                        "received_at": message.timestamp.isoformat(),
                        "is_read": message.is_read,
                        "created_at": notification["created_at"]
                    })
            except (json.JSONDecodeError, KeyError):
                # Skip messages that aren't properly formatted notifications
                continue
        
        return {
            "notifications": notifications,
            "total": len(notifications)
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get notifications: {str(e)}")

@router.post("/mark-read/{message_id}")
def mark_notification_as_read(
    message_id: int,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Mark a secret sharing notification as read.
    """
    try:
        message = db.query(DBMessage).filter(
            DBMessage.id == message_id,
            DBMessage.recipient_username == current_user
        ).first()
        
        if not message:
            raise HTTPException(status_code=404, detail="Notification not found")
        
        message.is_read = True
        db.commit()
        
        return {"message": "Notification marked as read"}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to mark as read: {str(e)}")