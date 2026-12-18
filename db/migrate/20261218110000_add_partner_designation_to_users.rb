class AddPartnerDesignationToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :partner_designation, :string
  end
end
