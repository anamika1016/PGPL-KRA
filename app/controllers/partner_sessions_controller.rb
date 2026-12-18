# Signs in an employee of a partner company who arrives with a signed partner form
# (see GuestHousePartners). They get their own partner account, e.g. "PGPL-1752", and can
# only use the guest house pages. A partner form can never sign in to a local account.
class PartnerSessionsController < ApplicationController
  skip_before_action :authenticate_user_for_request!
  skip_before_action :verify_authenticity_token, only: :create

  def create
    fields = GuestHousePartners.verify(params)
    if fields.nil?
      redirect_to new_user_session_path, alert: "This partner sign-in link is invalid or has expired. Please open Guest House again from your company portal."
      return
    end

    user = partner_user_for(fields)
    if user.nil?
      redirect_to new_user_session_path, alert: "Your email is already registered on this portal. Please sign in with your employee code, or contact IT."
      return
    end

    sign_out(:user) if user_signed_in? && current_user != user
    sign_in(:user, user)
    destination = fields[:to] == "records" ? records_guest_house_bookings_path : guest_house_bookings_path
    redirect_to destination, notice: "Welcome, #{user.display_name}. You are booking as a #{fields[:partner].code} employee."
  end

  private

  def partner_user_for(fields)
    partner_code = fields[:partner].code
    account_code = "#{partner_code}-#{fields[:emp_code].strip}".upcase
    email = fields[:email].strip.downcase

    # A partner account of the same company with this email (e.g. one an admin marked as a
    # partner account) is reused even if its code was typed differently ("ASA-023" vs "23").
    user = User.find_by(partner_company: partner_code, employee_code: account_code) ||
      User.where(partner_company: partner_code).find_by("LOWER(email) = ?", email)
    email_owner = User.where("LOWER(email) = ?", email).where.not(id: user&.id).first
    # Never take over a local account (or another partner's) that already uses this email.
    if user.nil? && email_owner.present?
      Rails.logger.warn("[Partner sign-in] #{account_code} refused: #{email} belongs to user ##{email_owner.id} (#{email_owner.employee_code}, partner_company=#{email_owner.partner_company.inspect})")
      return nil
    end

    user ||= User.new(partner_company: partner_code, employee_code: account_code, role: "employee", password: SecureRandom.base58(32))
    user.email = email if email_owner.nil?
    user.partner_name = fields[:name].presence || user.partner_name
    user.partner_mobile = fields[:mobile].presence || user.partner_mobile
    user.partner_designation = fields[:designation].presence || user.partner_designation
    user.save!
    user
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
    Rails.logger.warn("[Partner sign-in] #{partner_code} #{fields[:emp_code]}: #{e.message}")
    nil
  end
end
