import os
import json
import logging
from typing import Optional
from pydantic import BaseModel, Field
from langchain_community.llms import Ollama
from langchain_core.prompts import ChatPromptTemplate
from langchain_core.output_parsers import JsonOutputParser

logger = logging.getLogger(__name__)

class BookingIntent(BaseModel):
    intent: str = Field(description="Either 'book', 'check', 'cancel', 'help', or 'greeting'")
    movie_title: Optional[str] = Field(default=None, description="Name of the movie")
    date: Optional[str] = Field(default=None, description="Date in YYYY-MM-DD format")
    time: Optional[str] = Field(default=None, description="Time in HH:MM format")
    quantity: Optional[int] = Field(default=1, description="Number of tickets")
    booking_reference: Optional[str] = Field(default=None, description="Reference ID starting with TKT")

class TicketAgent:
    def __init__(self):
        host = os.getenv('OLLAMA_HOST', 'ollama:11434')
        model = os.getenv('OLLAMA_MODEL', 'llama3.2:3b')
        
        logger.info(f"Initializing Ollama with host: {host}, model: {model}")
        
        self.llm = Ollama(
            model=model,
            base_url=f"http://{host}",
            temperature=0.1,
            num_predict=512,
        )
        
        self.parser = JsonOutputParser(pydantic_object=BookingIntent)

    def process_message(self, user_input: str, current_date: str = "2026-06-27") -> BookingIntent:
        system_message = f"""
You are an AI ticket booking assistant for a movie theater on WhatsApp.
Extract the user's intent and relevant entities from their message.

Current date: {current_date}

Rules:
- If user says hi/hello/start → intent = 'greeting'
- If user wants to book tickets → intent = 'book'
- If user mentions reference (TKT-XXXX) and wants to cancel → intent = 'cancel'
- If user asks for help → intent = 'help'

For bookings, extract:
- movie_title: The movie name
- date: Convert 'today' to current date, 'tomorrow' to next day, in YYYY-MM-DD format
- time: In HH:MM format (24-hour)
- quantity: Number of tickets (default 1 if not specified)

If information is missing, leave fields as null.

Your response must be valid JSON.
"""

        prompt = ChatPromptTemplate.from_messages([
            ("system", system_message),
            ("human", "{user_input}")
        ])

        try:
            chain = prompt | self.llm | self.parser
            result = chain.invoke({
                "user_input": user_input,
                "current_date": current_date
            })
            
            if isinstance(result, dict):
                return BookingIntent(**result)
            else:
                return BookingIntent(intent="help")
                    
        except Exception as e:
            logger.error(f"AI Parsing Error: {str(e)}")
            return self._fallback_parse(user_input, current_date)

    def _fallback_parse(self, user_input: str, current_date: str) -> BookingIntent:
        user_input_lower = user_input.lower()
        
        if any(word in user_input_lower for word in ['hi', 'hello', 'hey', 'start']):
            return BookingIntent(intent="greeting")
        
        if 'cancel' in user_input_lower or 'tkt-' in user_input_lower:
            import re
            ref_match = re.search(r'TKT-[A-Z0-9]{8}', user_input.upper())
            if ref_match:
                return BookingIntent(intent="cancel", booking_reference=ref_match.group())
            return BookingIntent(intent="cancel")
        
        if 'check' in user_input_lower or 'status' in user_input_lower:
            import re
            ref_match = re.search(r'TKT-[A-Z0-9]{8}', user_input.upper())
            if ref_match:
                return BookingIntent(intent="check", booking_reference=ref_match.group())
            return BookingIntent(intent="check")
        
        if 'book' in user_input_lower or 'ticket' in user_input_lower or 'seat' in user_input_lower:
            import re
            movie_match = re.search(r'book\s+(\d+)?\s*(?:tickets?\s+)?for\s+([a-zA-Z0-9\s]+?)(?:\s+on|\s+at|\s+$)', user_input_lower)
            if movie_match:
                quantity = int(movie_match.group(1)) if movie_match.group(1) else 1
                movie = movie_match.group(2).strip()
                return BookingIntent(intent="book", movie_title=movie.title(), quantity=quantity)
            return BookingIntent(intent="book")
        
        return BookingIntent(intent="help")

_agent_instance = None

def process_message(user_input: str) -> BookingIntent:
    global _agent_instance
    if _agent_instance is None:
        _agent_instance = TicketAgent()
    return _agent_instance.process_message(user_input)  