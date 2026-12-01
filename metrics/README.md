# Metrics snapshots

Weekly snapshots are collected by the scheduled GitHub Actions workflow and stored as JSON in this folder.

For **private Traffic data** (views, unique visitors, clones), create a fine-grained GitHub token with repository read access and add it as Actions secret `GH_TRAFFIC_TOKEN`. If omitted, workflow records only public metrics. Never commit tokens.

Public stars/forks/issues/release downloads are not unique visitors or installs. GitHub Traffic has a rolling 14-day window.
