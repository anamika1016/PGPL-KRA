# Employees of a partner company (e.g. PGPL) who come over a signed partner link to book
# this company's guest house get their own account, marked with the partner company.
class AddPartnerFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :partner_company, :string
    add_column :users, :partner_name, :string
    add_column :users, :partner_mobile, :string
    add_index :users, :partner_company
  end
end
