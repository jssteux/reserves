package fr.amo.reserves.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.CommandLineRunner;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * Complète les bases créées avant le mode hors ligne (uuid, version, date de modification).
 * Sans effet sur une base neuve.
 */
@Component
@Order(0)
public class MigrationDonnees implements CommandLineRunner {
    private static final Logger LOG = LoggerFactory.getLogger(MigrationDonnees.class);
    private final JdbcTemplate jdbc;

    public MigrationDonnees(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public void run(String... args) {
        int n = jdbc.update("update reserve set uuid = cast(random_uuid() as varchar) where uuid is null")
                + jdbc.update("update reserve set version = 0 where version is null")
                + jdbc.update("update reserve set date_modification = current_timestamp where date_modification is null")
                + jdbc.update("update pv_reception set date_creation = current_timestamp where date_creation is null")
                + jdbc.update("update photo set uuid = cast(random_uuid() as varchar) where uuid is null");
        if (n > 0) {
            LOG.info("Migration hors ligne : {} lignes complétées", n);
        }
    }
}
