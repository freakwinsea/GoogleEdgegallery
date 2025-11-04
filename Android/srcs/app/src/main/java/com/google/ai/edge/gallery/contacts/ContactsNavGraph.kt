/*
 * Copyright 2025 Google LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
package com.google.ai.edge.gallery.contacts

import androidx.compose.runtime.Composable
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable

@Composable
fun ContactsNavGraph(navController: NavHostController) {
    NavHost(navController = navController, startDestination = "contacts") {
        composable("contacts") {
            ContactsScreen(
                onAddContact = { navController.navigate("add_edit_contact") },
                onContactClick = { contactId ->
                    navController.navigate("contact_detail/$contactId")
                }
            )
        }
        composable("add_edit_contact") {
            AddEditContactScreen(onSave = { navController.popBackStack() })
        }
        composable("add_edit_contact/{contactId}") { backStackEntry ->
            AddEditContactScreen(onSave = { navController.popBackStack() })
        }
    }
}
