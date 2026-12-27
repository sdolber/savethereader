# The cookie is encrypted, HttpOnly, SameSite=Lax and, in production, Secure.
Rails.application.config.session_store :cookie_store, key: "_savethereader_session", expire_after: 30.days
