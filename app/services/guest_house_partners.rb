require "openssl"
require "net/http"
require "json"

# Guest houses of partner companies that run their own copy of this portal on another server
# (e.g. ASA <-> PGPL). An employee picks a partner guest house, is sent to the partner portal
# with a signed form, gets a partner account there and books; the partner's guest house admin
# then does acceptance, check-in, bill and payment on the partner portal.
#
# Server settings (/etc/kra.env), same secret on both portals of a pair:
#   GUEST_HOUSE_COMPANY_CODE=ASA
#   GUEST_HOUSE_PARTNERS=PGPL|PGPL Guest House (Jabalpur)|https://kra.pgplindia.co.in
#   GUEST_HOUSE_PARTNER_SECRET_PGPL=<long random shared secret>
# Several partners: separate entries in GUEST_HOUSE_PARTNERS with ";".
class GuestHousePartners
  Partner = Struct.new(:code, :label, :url, :secret, keyword_init: true)

  LANDING_PAGES = %w[book records].freeze
  VALID_FOR = 5.minutes
  FIELDS = %i[from emp_code name email mobile designation to expires_at].freeze

  class << self
    def company_code
      ENV.fetch("GUEST_HOUSE_COMPANY_CODE", "ASA").to_s.strip.upcase.presence || "ASA"
    end

    def all
      ENV["GUEST_HOUSE_PARTNERS"].to_s.split(";").filter_map do |entry|
        code, label, url = entry.split("|").map { |part| part.to_s.strip }
        code = code.to_s.upcase
        next if code.blank? || url.blank? || code == company_code

        secret = ENV["GUEST_HOUSE_PARTNER_SECRET_#{code}"].to_s
        next if secret.blank?

        Partner.new(code: code, label: label.presence || "#{code} Guest House", url: url.chomp("/"), secret: secret)
      end
    end

    def find(code)
      all.find { |partner| partner.code == code.to_s.strip.upcase }
    end

    def any?
      all.any?
    end

    # Form fields an employee of this company carries to the partner portal.
    def outgoing_fields(partner, user, to:, now: Time.current)
      fields = {
        from: company_code,
        emp_code: user.employee_code.to_s.strip,
        name: user.display_name.to_s,
        email: user.email.to_s.strip.downcase,
        mobile: (user.mapped_employee_detail&.mobile_number || user.partner_mobile).to_s,
        designation: user.designation_label.to_s,
        to: LANDING_PAGES.include?(to.to_s) ? to.to_s : "book",
        expires_at: (now + VALID_FOR).to_i.to_s
      }
      fields.merge(signature: sign(partner.secret, fields))
    end

    def sign_in_url(partner)
      "#{partner.url}/partner-sign-in"
    end

    # Returns the verified fields (with :partner) or nil.
    def verify(params, now: Time.current)
      partner = find(params[:from])
      return nil if partner.nil?

      fields = FIELDS.index_with { |key| params[key].to_s }
      expires_at = Integer(fields[:expires_at], exception: false)
      return nil if expires_at.nil? || expires_at < now.to_i || expires_at > (now + VALID_FOR + 1.minute).to_i
      return nil if fields[:emp_code].blank? || fields[:email].blank?
      return nil unless ActiveSupport::SecurityUtils.secure_compare(params[:signature].to_s, sign(partner.secret, fields))

      fields.merge(partner: partner)
    end

    BOOKING_FIELDS = %i[from emp_code email scope expires_at].freeze
    BOOKING_SCOPES = %w[mine all].freeze

    # Bookings an employee of this company made on the partner portal ("mine"), or all of
    # this company's employees' bookings there ("all", for HOD). Returns an array of hashes,
    # or nil when the partner portal could not be reached.
    def fetch_bookings(partner, user, scope: "mine", now: Time.current)
      fields = {
        from: company_code,
        emp_code: user.employee_code.to_s.strip,
        email: user.email.to_s.strip.downcase,
        scope: BOOKING_SCOPES.include?(scope.to_s) ? scope.to_s : "mine",
        expires_at: (now + VALID_FOR).to_i.to_s
      }
      fields[:signature] = sign_bookings(partner.secret, fields)

      uri = URI("#{partner.url}/partner-bookings")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 3, read_timeout: 5) do |http|
        http.post(uri.request_uri, URI.encode_www_form(fields), "Content-Type" => "application/x-www-form-urlencoded", "Accept" => "application/json")
      end
      return nil unless response.is_a?(Net::HTTPSuccess)

      Array(JSON.parse(response.body)["bookings"])
    rescue StandardError => e
      Rails.logger.warn("[Partner bookings] #{partner.code}: #{e.class}: #{e.message}")
      nil
    end

    # Verifies a bookings request from a partner portal. Returns the fields (with :partner) or nil.
    def verify_bookings(params, now: Time.current)
      partner = find(params[:from])
      return nil if partner.nil?

      fields = BOOKING_FIELDS.index_with { |key| params[key].to_s }
      expires_at = Integer(fields[:expires_at], exception: false)
      return nil if expires_at.nil? || expires_at < now.to_i || expires_at > (now + VALID_FOR + 1.minute).to_i
      return nil unless BOOKING_SCOPES.include?(fields[:scope])
      return nil unless ActiveSupport::SecurityUtils.secure_compare(params[:signature].to_s, sign_bookings(partner.secret, fields))

      fields.merge(partner: partner)
    end

    private

    def sign_bookings(secret, fields)
      payload = BOOKING_FIELDS.map { |key| fields[key].to_s }.join("|")
      OpenSSL::HMAC.hexdigest("SHA256", secret, "bookings-v1|#{payload}")
    end

    def sign(secret, fields)
      payload = FIELDS.map { |key| fields[key].to_s }.join("|")
      OpenSSL::HMAC.hexdigest("SHA256", secret, "v1|#{payload}")
    end
  end
end
