# A guest house listed here but run by a partner company (e.g. PGPL). Bookings for it are
# made on that company's portal through the partner sign-in.
class AddPartnerCompanyToGuestHouses < ActiveRecord::Migration[8.0]
  def change
    add_column :guest_houses, :partner_company, :string
  end
end
