from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session
from database.db import get_db, QRItem, QRShare, User
from services.auth_service import AuthService
import base64
import json
import cv2
import numpy as np
from typing import Optional

router = APIRouter(prefix="/shares", tags=["Shares"])

class SaveGeneratedRequest(BaseModel):
	qr_base64: str
	decryption_key: Optional[str] = None

class SendShareRequest(BaseModel):
	recipient_username: str
	qr_item_id: Optional[int] = None
	qr_base64: Optional[str] = None
	decryption_key: Optional[str] = None


def _extract_qr_payload(qr_base64: str) -> Optional[dict]:
	try:
		# Clean data URL prefix if present
		clean_b64 = qr_base64.split(',')[-1] if qr_base64.startswith('data:image') else qr_base64
		img_data = base64.b64decode(clean_b64)
		np_arr = np.frombuffer(img_data, np.uint8)
		img = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)
		if img is None:
			return None
		detector = cv2.QRCodeDetector()
		data, points, _ = detector.detectAndDecode(img)
		if not data:
			return None
		return json.loads(data)
	except Exception:
		return None

@router.post('/generated/save')
def save_generated_qr(payload: SaveGeneratedRequest, db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	qr_base64 = payload.qr_base64
	payload_json = None
	if qr_base64:
		p = _extract_qr_payload(qr_base64)
		payload_json = json.dumps(p) if p else None
	item = QRItem(owner_username=current_user, qr_base64=qr_base64, payload_json=payload_json, decryption_key=payload.decryption_key)
	db.add(item)
	db.commit()
	db.refresh(item)
	return {"id": item.id, "qr_base64": item.qr_base64, "payload": json.loads(item.payload_json) if item.payload_json else None, "decryption_key": item.decryption_key, "created_at": item.created_at.isoformat() if item.created_at else None}

@router.get('/generated')
def list_generated_qr(db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	items = db.query(QRItem).filter(QRItem.owner_username == current_user).order_by(QRItem.id.desc()).all()
	return [
		{"id": i.id, "qr_base64": i.qr_base64, "payload": json.loads(i.payload_json) if i.payload_json else None, "decryption_key": i.decryption_key, "created_at": i.created_at.isoformat() if i.created_at else None}
		for i in items
	]

@router.post('/send')
def send_share(body: SendShareRequest, db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	if not body.qr_item_id and not body.qr_base64:
		raise HTTPException(status_code=400, detail="Provide qr_item_id or qr_base64")
	# Validate recipient
	recipient = db.query(User).filter(User.username == body.recipient_username).first()
	if not recipient:
		raise HTTPException(status_code=404, detail="Recipient not found")
	if body.qr_item_id:
		item = db.query(QRItem).filter(QRItem.id == body.qr_item_id, QRItem.owner_username == current_user).first()
		if not item:
			raise HTTPException(status_code=404, detail="QR item not found")
		qr_base64 = item.qr_base64
		payload_json = item.payload_json
		dec_key = item.decryption_key
	else:
		qr_base64 = body.qr_base64
		payload = _extract_qr_payload(qr_base64) if qr_base64 else None
		payload_json = json.dumps(payload) if payload else None
		dec_key = body.decryption_key
	share = QRShare(
		qr_item_id=body.qr_item_id,
		qr_base64=qr_base64,
		payload_json=payload_json,
		decryption_key=dec_key,
		sender_username=current_user,
		recipient_username=body.recipient_username,
		is_read=False
	)
	db.add(share)
	db.commit()
	db.refresh(share)
	return {"id": share.id}

@router.get('/received')
def list_received(db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	shares = db.query(QRShare).filter(QRShare.recipient_username == current_user).order_by(QRShare.id.desc()).all()
	return [
		{
			"id": s.id,
			"qr_base64": s.qr_base64,
			"payload": json.loads(s.payload_json) if s.payload_json else None,
			"decryption_key": s.decryption_key,
			"sender": s.sender_username,
			"is_read": s.is_read,
			"created_at": s.created_at.isoformat() if s.created_at else None,
		}
		for s in shares
	]

@router.get('/sent')
def list_sent(db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	shares = db.query(QRShare).filter(QRShare.sender_username == current_user).order_by(QRShare.id.desc()).all()
	return [
		{
			"id": s.id,
			"qr_base64": s.qr_base64,
			"payload": json.loads(s.payload_json) if s.payload_json else None,
			"recipient": s.recipient_username,
			"decryption_key": s.decryption_key,
			"is_read": s.is_read,
			"created_at": s.created_at.isoformat() if s.created_at else None,
		}
		for s in shares
	]

@router.get('/unread-count')
def unread_count(db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	count = db.query(QRShare).filter(QRShare.recipient_username == current_user, QRShare.is_read == False).count()
	return {"count": count}

@router.post('/{share_id}/mark-read')
def mark_read(share_id: int, db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	share = db.query(QRShare).filter(QRShare.id == share_id, QRShare.recipient_username == current_user).first()
	if not share:
		raise HTTPException(status_code=404, detail="Share not found")
	share.is_read = True
	db.commit()
	return {"status": "ok"}

@router.post('/{share_id}/consume')
def consume_share(share_id: int, db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	share = db.query(QRShare).filter(QRShare.id == share_id, QRShare.recipient_username == current_user).first()
	if not share:
		raise HTTPException(status_code=404, detail="Share not found")
	db.delete(share)
	db.commit()
	return {"status": "consumed"}

@router.delete('/generated/{item_id}')
def delete_generated(item_id: int, db: Session = Depends(get_db), current_user: str = Depends(AuthService.get_current_user)):
	item = db.query(QRItem).filter(QRItem.id == item_id, QRItem.owner_username == current_user).first()
	if not item:
		raise HTTPException(status_code=404, detail="Item not found")
	# Detach all shares referencing this item to avoid FK violation
	shares = db.query(QRShare).filter(QRShare.qr_item_id == item_id).all()
	for s in shares:
		s.qr_item_id = None
	# Ensure updates are flushed before delete
	db.flush()
	db.delete(item)
	db.commit()
	return {"status": "deleted"} 