# Answers a partner portal's signed server-to-server request for the guest house bookings
# its employees made here, so they also show in "My Booking Records" on their own portal.
class PartnerBookingsController < ApplicationController
  skip_before_action :authenticate_user_for_request!
  skip_before_action :verify_authenticity_token
  skip_before_action :restrict_partner_users

  LIMIT = 200

  def index
    fields = GuestHousePartners.verify_bookings(params)
    return head(:forbidden) if fields.nil?

    users = User.where(partner_company: fields[:partner].code)
    if fields[:scope] == "mine"
      account_code = "#{fields[:partner].code}-#{fields[:emp_code].strip}".upcase
      users = users.where(employee_code: account_code).or(users.where("LOWER(email) = ?", fields[:email].strip.downcase))
    end

    bookings = GuestHouseBooking.where(user_id: users.select(:id))
                                .includes(:guest_house, :guest_house_booking_guests, user: :employee_detail)
                                .order(created_at: :desc)
                                .limit(LIMIT)
    render json: { bookings: bookings.map { |booking| booking_json(booking) } }
  end

  private

  def booking_json(booking)
    guests = booking.external_booking? ? booking.guest_house_booking_guests.map(&:full_name).compact_blank : []
    {
      reference: booking.booking_reference_label,
      guest_house: booking.guest_house&.name,
      booking_for: booking.booking_for_label,
      booked_by: booking.requester_name,
      employee_code: booking.user&.employee_code.to_s.sub(/\A#{Regexp.escape(booking.user&.partner_company.to_s)}-/i, ""),
      guests: guests,
      checkin: "#{booking.booking_date&.strftime('%d %b %Y')} #{booking.checkin_label}".strip,
      checkout: "#{booking.effective_checkout_date&.strftime('%d %b %Y')} #{booking.checkout_label}".strip,
      rooms: booking.rooms_count,
      status: booking.status.to_s.humanize,
      payment_status: booking.payment_status.to_s.humanize,
      amount: booking.invoice_total.to_d.positive? ? format("%.2f", booking.invoice_total) : nil,
      booked_on: booking.created_at&.strftime("%d %b %Y")
    }
  end
end
