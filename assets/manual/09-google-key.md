# How to get your Google map key

This one takes about ten minutes, and is easier on a computer. Google gives free use each month: 10,000 openings of the map and 5,000 searches when this page was written. Above that Google may charge you, so step 5 sets a limit.

**1. Make a project**

1. Open the Google Cloud console and sign in with your Google account.
2. Choose **Create Project**, and give it a name, such as "My castle map".

-> https://console.cloud.google.com/projectcreate | Make a Google project

**2. Switch on billing**

Google asks for a billing account before a map works, even if you stay inside the free use. Open **Billing** and follow the steps there.

-> https://console.cloud.google.com/billing | Open Billing

**3. Switch on two services**

Open each one and tap **Enable**.

-> https://console.cloud.google.com/apis/library/maps-backend.googleapis.com | Maps JavaScript API
-> https://console.cloud.google.com/apis/library/places.googleapis.com | Places API (New)

**4. Make the key**

1. Open **Google Maps Platform**, then **Keys & Credentials**.
2. Tap **Create credentials**, then **API key**.
3. In **Select API restrictions** keep only **Maps JavaScript API** and **Places API (New)**.
4. Tap **Create**, and copy the key.

-> https://console.cloud.google.com/google/maps-apis/credentials | Open Keys & Credentials

**5. Set a daily limit**

1. Open **Google Maps Platform**, then **Quotas**.
2. Choose **Maps JavaScript API**, find the map loads for each day, and tap **Edit**. A small number such as 100 is plenty for one person.
3. Do the same for **Places API (New)**.

-> https://console.cloud.google.com/google/maps-apis/quotas | Open Quotas

**6. Put it in this app**

Open **Settings**, then **Map key**. Tap **Paste**, then **Keep it**, and open the Map.

**If Google says no**

- *Billing to be switched on*: go back to step 2.
- *May not use the map yet*, or *may not search yet*: go back to step 3, and look at the list in step 4.
- *Did not accept this key*: copy it again. A new key can need five minutes before it works.

> For more safety you can limit the key to this app's own page: open the key, under **Application restrictions** choose **Websites**, and add **appassets.androidplatform.net**. If the map then says the key is limited to other websites, choose **None** again.
