module GuestHousesHelper
  # "Belongs To" choices in Guest House Master: this company or a connected partner company.
  def guest_house_owner_options(house)
    options = [ [ "#{GuestHousePartners.company_code} (this portal)", "" ] ]
    options += GuestHousePartners.all.map { |partner| [ "#{partner.code} (#{partner.code} portal)", partner.code ] }
    if house.partner_company.present? && options.none? { |_, code| code == house.partner_company }
      options << [ "#{house.partner_company} (not connected)", house.partner_company ]
    end
    options_for_select(options, house.partner_company.to_s)
  end
end
