This agent is currently working on adding a "Contacts" feature to the application.

**Progress so far:**
*   The Room persistence library has been added to the project to serve as the local database for contacts.
*   The data layer has been created, including the `Contact` entity, `ContactDao`, `AppDatabase`, `DatabaseModule`, and `ContactRepository`.
*   The UI for the contacts feature has been created, including the `ContactsScreen`, `AddEditContactScreen`, and their corresponding ViewModels.
*   The navigation has been updated to make the `ContactsScreen` the main screen of the application.

**Current Blocker:**
The build is currently failing because the Android SDK cannot be located in the environment. A `setup.sh` script will be available in the next session to configure the Android SDK and resolve this issue.
