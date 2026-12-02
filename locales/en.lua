local Translations = {
    error = {
        smash_own = "You can't scrap a vehicle someone owns",
        cannot_scrap = 'This vehicle cannot be scrapped',
        not_driver = 'You are not the driver',
        not_in_vehicle = 'Drive the vehicle into the yard first',
        demolish_vehicle = 'You are not allowed to demolish vehicles now',
        canceled = 'Canceled',
        too_soon = 'Give the crew a minute before the next one',
    },
    success = {
        scrapped = 'The vehicle has been scrapped',
    },
    text = {
        scrapyard = 'Scrap Yard',
        disassemble_vehicle_target = 'Disassemble vehicle',
        email_list_target = 'Vehicle list',
        demolish_vehicle = 'Demolishing the vehicle...',
        list_subtitle = 'Vehicles we take right now',
    },
    email = {
        sender = "Turner's Auto Wrecking",
        message = 'You can demolish these, and keep what you get as long as you don\'t bother me: ',
    },
    progress = {
        cancel_hint = '[X] cancel',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true,
})
