# Sends the signed-in employee to a partner company's portal to book its guest house
# (or see bookings made there). Uses an auto-submitting POST form so the employee's name,
# email and mobile never appear in a URL or in web server access logs.
class GuestHousePartnerLinksController < ApplicationController
  def show
    if current_user.partner_company.present?
      redirect_to guest_house_bookings_path, alert: "Partner guest houses can be booked from your own company's portal."
      return
    end

    @partner = GuestHousePartners.find(params[:code])
    unless @partner
      redirect_to guest_house_bookings_path, alert: "This partner guest house is not connected yet. Please contact IT."
      return
    end

    @action_url = GuestHousePartners.sign_in_url(@partner)
    @fields = GuestHousePartners.outgoing_fields(@partner, current_user, to: params[:to])
    render layout: false
  end
end
