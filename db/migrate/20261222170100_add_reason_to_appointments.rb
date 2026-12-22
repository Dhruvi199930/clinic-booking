class AddReasonToAppointments < ActiveRecord::Migration[8.0]
  # What the patient says the visit is for. Separate from staff notes.
  def change
    add_column :appointments, :reason, :text
  end
end
