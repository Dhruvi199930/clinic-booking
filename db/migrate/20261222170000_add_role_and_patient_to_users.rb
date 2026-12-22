class AddRoleAndPatientToUsers < ActiveRecord::Migration[8.0]
  # Staff run the clinic; patients book for themselves. A patient account is
  # linked to the patient record the clinic already uses for appointments.
  def change
    add_column :users, :role, :string, null: false, default: "staff"
    add_reference :users, :patient, foreign_key: true, index: { unique: true }
  end
end
