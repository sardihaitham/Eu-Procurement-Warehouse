-- The quality flag and the clean value must agree with each other and with the reported value.
select publication_number, total_value_eur, total_value_quality, total_value_eur_clean
from {{ ref('fct_award_notices') }}
where (total_value_quality = 'ok' and (
            total_value_eur_clean is distinct from total_value_eur
         or total_value_eur is null
         or total_value_eur < {{ var('min_plausible_value_eur') }}
         or total_value_eur = 1234
         or total_value_eur >= {{ var('max_plausible_value_eur') }}))
   or (total_value_quality <> 'ok' and total_value_eur_clean is not null)
   or (total_value_quality = 'placeholder_like' and total_value_eur >= {{ var('min_plausible_value_eur') }} and total_value_eur <> 1234)
   or (total_value_quality = 'extreme' and (total_value_eur is null or total_value_eur < {{ var('max_plausible_value_eur') }}))
