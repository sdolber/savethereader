require "uri"

# Loaded before Rails reads DATABASE_URL, whose own error for a malformed address
# prints it whole, password included.
module DatabaseUrl
  HELP = <<~TEXT.freeze
    ERROR: DATABASE_URL isn't a valid address. (Not shown here, as it holds the password.)
    - Replace [YOUR-PASSWORD] including its square brackets.
    - Leave out quotes, spaces and line breaks.
    - If the password has characters other than letters and numbers, encode them
      (@ is %40, # is %23, / is %2F, ? is %3F, % is %25) or reset it in Supabase.
  TEXT

  def self.valid?(url)
    uri = URI.parse(url)
    %w[postgres postgresql].include?(uri.scheme) && uri.host.to_s != ""
  rescue URI::Error
    false
  end

  def self.check!(url = ENV["DATABASE_URL"])
    abort HELP unless url.to_s == "" || valid?(url)
  end
end
