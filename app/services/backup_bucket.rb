require "net/http"

# Stores backups in a Railway storage bucket, or any other S3-compatible one.
# There's one file per day of the month, so a new one replaces last month's.
class BackupBucket
  class Error < StandardError; end

  VARIABLES = %w[BUCKET ENDPOINT ACCESS_KEY_ID SECRET_ACCESS_KEY].freeze

  def self.configured? = VARIABLES.all? { |name| ENV[name].present? }

  def self.key(day) = format("savethereader-day-%02d.json.gz", day)

  def initialize(env = ENV)
    @bucket = env.fetch("BUCKET")
    @endpoint = URI(env.fetch("ENDPOINT"))
    @path_style = env["BUCKET_URL_STYLE"] == "path"
    @signer = Aws::Sigv4::Signer.new(service: "s3", region: env["REGION"].presence || "auto", uri_escape_path: false,
      access_key_id: env.fetch("ACCESS_KEY_ID"), secret_access_key: env.fetch("SECRET_ACCESS_KEY"))
  end

  def write(key, data) = request(Net::HTTP::Put, key, data)
  def read(key) = request(Net::HTTP::Get, key)

  # Raises unless the bucket can be reached with these settings.
  def check = request(Net::HTTP::Get, "?list-type=2&max-keys=1")

  private
    def request(verb, path, body = nil)
      uri = url(path)
      signature = @signer.sign_request(http_method: verb::METHOD, url: uri.to_s, body: body.to_s)
      request = verb.new(uri, signature.headers)
      request.body = body

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 30) { |http| http.request(request) }
      return response.body if response.is_a?(Net::HTTPSuccess)
      raise Error, "the bucket answered with #{response.code} #{response.body.to_s[%r{<Code>(\w+)</Code>}, 1]}".strip
    rescue *SupabaseAuth::NETWORK_ERRORS => e
      raise Error, "the bucket can't be reached (#{e.class})"
    end

    def url(path)
      host = @path_style ? @endpoint.host : "#{@bucket}.#{@endpoint.host}"
      port = ":#{@endpoint.port}" unless @endpoint.port == @endpoint.default_port
      URI("#{@endpoint.scheme}://#{host}#{port}/#{"#{@bucket}/" if @path_style}#{path}")
    end
end
