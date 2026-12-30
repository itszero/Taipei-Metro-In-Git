#!/usr/bin/env ruby
# Downloads the metro data used by main.rb from TDX (https://tdx.transportdata.tw).
require 'io/console'
require 'json'
require 'net/http'
require 'uri'

TOKEN_URL = URI('https://tdx.transportdata.tw/auth/realms/TDXConnect/protocol/openid-connect/token')
API_BASE = 'https://tdx.transportdata.tw/api/basic/v2/Rail/Metro'
OPERATORS = %w[TRTC TYMC TRTCMG NTMC NTRT]
DATASETS = %w[StationOfLine Line]
MAX_ATTEMPTS = 4
DEFAULT_RETRY_DELAY = 20 # seconds; TDX limits the number of calls per minute

class FetchError < StandardError; end

def credential(env_name, label, secret = false)
  value = ENV[env_name].to_s.strip
  return value unless value.empty?

  if secret && $stdin.tty?
    value = $stdin.getpass("#{label}: ")
  else
    print "#{label}: "
    $stdout.flush
    value = $stdin.gets
  end
  value = value.to_s.strip
  abort "#{label} is required." if value.empty?
  value
end

def request(uri, req)
  attempt = 1
  loop do
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 60) { |http| http.request(req) }
    return res unless res.code == '429' && attempt < MAX_ATTEMPTS

    delay = res['Retry-After'].to_i
    delay = DEFAULT_RETRY_DELAY unless delay.positive?
    puts "  Rate limited, retrying in #{delay}s..."
    sleep delay
    attempt += 1
  end
rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => e
  raise FetchError, "#{e.class}: #{e.message}"
end

def parse_json(body)
  JSON.parse(body.dup.force_encoding('UTF-8'))
rescue JSON::ParserError
  raise FetchError, 'response is not valid JSON'
end

def fetch_token(key, secret)
  req = Net::HTTP::Post.new(TOKEN_URL)
  req.set_form_data('grant_type' => 'client_credentials', 'client_id' => key, 'client_secret' => secret)
  res = request(TOKEN_URL, req)
  raise FetchError, "HTTP #{res.code} #{res.body}" unless res.is_a?(Net::HTTPSuccess)

  parse_json(res.body).fetch('access_token')
end

def fetch_dataset(dataset, operator, token)
  uri = URI("#{API_BASE}/#{dataset}/#{operator}?%24format=JSON")
  req = Net::HTTP::Get.new(uri)
  req['Authorization'] = "Bearer #{token}"
  res = request(uri, req)
  raise FetchError, "#{dataset}: HTTP #{res.code} #{res.body.to_s[0, 200]}" unless res.is_a?(Net::HTTPSuccess)

  data = parse_json(res.body)
  raise FetchError, "#{dataset}: unexpected response" unless data.is_a?(Array)

  data
end

if $PROGRAM_NAME == __FILE__
  begin
    key = credential('TDX_API_KEY', 'TDX API key (Client ID)')
    secret = credential('TDX_API_SECRET', 'TDX API secret (Client Secret)', true)
    token = fetch_token(key, secret)
  rescue Interrupt
    abort "\nCancelled."
  rescue FetchError => e
    abort "Unable to get an access token: #{e.message}"
  end

  failed = []
  OPERATORS.each do |operator|
    puts "Fetching #{operator}..."
    begin
      # main.rb needs both files of an operator, so only write them once both are here
      results = DATASETS.map { |dataset| [dataset, fetch_dataset(dataset, operator, token)] }
      empty = results.select { |_, data| data.empty? }.map(&:first)
      unless empty.empty?
        puts "  Skipped: TDX has no #{empty.join(' or ')} data for #{operator}"
        next
      end
      results.each do |dataset, data|
        filename = "#{dataset}-#{operator}.json"
        File.write(File.join(__dir__, filename), JSON.pretty_generate(data) + "\n")
        puts "  Saved #{filename} (#{data.size} records)"
      end
    rescue Interrupt
      abort "\nCancelled."
    rescue FetchError => e
      warn "  Failed: #{e.message}"
      failed << operator
    end
  end

  abort "Could not fetch: #{failed.join(', ')}. Existing files for them were left as is." unless failed.empty?
  puts 'Done. Run `ruby main.rb` next.'
end
