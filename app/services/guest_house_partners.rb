require "openssl"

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

    private

    def sign(secret, fields)
      payload = FIELDS.map { |key| fields[key].to_s }.join("|")
      OpenSSL::HMAC.hexdigest("SHA256", secret, "v1|#{payload}")
    end
  end
end
