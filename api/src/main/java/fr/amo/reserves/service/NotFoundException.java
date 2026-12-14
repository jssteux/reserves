package fr.amo.reserves.service;

public class NotFoundException extends RuntimeException {
    public NotFoundException(String objet, Object id) {
        super(objet + " introuvable : " + id);
    }
}
