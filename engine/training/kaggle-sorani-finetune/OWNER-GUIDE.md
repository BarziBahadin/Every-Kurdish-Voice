# Train the live Sorani model on Kaggle (free)

You need a Kaggle account with a checked phone number. Without that, you can't turn on the GPU.

## 1. Upload

- Go to kaggle.com, then **Create**, then **New Notebook**.
- Click **File**, then **Import Notebook**.
- Pick the file `ekv-sorani-live.ipynb` from this folder.

## 2. Turn on GPU and Internet

- On the right, open **Settings**.
- **Accelerator:** pick **GPU T4 x2**.
- **Internet:** switch it **On**.

## 3. Press Run

- At the top right, click **Save Version**.
- Pick **Save & Run All**, then click **Save**.
- Close the page. It runs by itself for about 6 to 10 hours.

When it's done, open your notebook and go to **Output**. Download `ekv-sorani-live.zip` and tell Claude where it is.
