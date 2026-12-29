---
layout: labs-page
seo: true
image: /assets/images/social-card.png
title: "All Recipes"
permalink: /recipes/
---

# Recipes

Each recipe names a specific kind of work, gives the procedure, and shows the data from real applications. Each one is explicit about where and how it fails. Read [the introduction](/) first if you haven't.

| # | Recipe | Pattern | Substrate |
|---|--------|---------|-----------|
{% assign sorted = site.recipes | sort: "recipe" %}
{% for r in sorted %}| {{ r.recipe }} | [{{ r.title }}]({{ r.url }}) | **{{ r.pattern }}** | {{ r.substrate }} |
{% endfor %}
