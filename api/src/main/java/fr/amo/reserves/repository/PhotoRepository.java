package fr.amo.reserves.repository;

import fr.amo.reserves.domain.Photo;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PhotoRepository extends JpaRepository<Photo, Long> {
    java.util.Optional<Photo> findByUuid(String uuid);
}
