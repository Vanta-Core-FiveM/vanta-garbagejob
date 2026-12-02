local Translations = {
    error = {
        ['cancled'] = 'Canceled',
        ['no_truck'] = 'You have no truck!',
        ['not_enough'] = 'Not Enough Money (%{value} required)',
        ['too_far'] = 'You are too far away from the bin',
        ['too_far_truck'] = 'Get closer to the back of the truck',
        ['truck_far'] = 'Park the truck closer to the bins',
        ['too_fast'] = 'You got here suspiciously fast',
        ['early_finish'] = 'Due to early finish (Completed: %{completed} Total: %{total}), your deposit will not be returned.',
        ['truck_not_back'] = 'The truck is not back at the depot, so your deposit will not be returned.',
        ['never_clocked_on'] = 'You never clocked on!',
        ['all_occupied'] = 'All parking spots are occupied',
        ['job'] = 'You must get the job from the job center (and be on duty)',
        ['on_route'] = 'Finish your route first',
        ['collect_first'] = 'Collect your paycheck first',
        ['route_limit'] = 'No more routes for now, come back later',
    },
    success = {
        ['clear_routes'] = 'Cleared users routes they had %{value} routes stored',
        ['pay_slip'] = 'You got $%{total}, your payslip %{deposit} got paid to your bank account!',
    },
    target = {
        ['talk'] = 'Talk to Garbageman',
        ['grab_garbage'] = 'Grab garbage bag',
        ['dispose_garbage'] = 'Dispose Garbage Bag',
    },
    menu = {
        ['header'] = 'Garbage Main Menu',
        ['collect'] = 'Collect Paycheck',
        ['return_collect'] = 'Return truck and collect paycheck here!',
        ['route'] = 'Request Route',
        ['request_route'] = 'Request a garbage Route',
        ['request_route_deposit'] = 'Take a truck ($%{value} deposit)',
    },
    info = {
        ['deposit_paid'] = 'You have paid $%{value} deposit!',
        ['bags_left'] = 'There are still %{value} bags left!',
        ['bags_still'] = 'There is still %{value} bag over there!',
        ['all_bags'] = 'All garbage bags are done, proceed to the next location!',
        ['done_working'] = 'You are done working! Go back to the depot.',
        ['started'] = 'You have started working, location marked on GPS!',
        ['grab_garbage'] = '[E] Grab a garbage bag',
        ['dispose_garbage'] = '[E] Dispose of Garbage Bag',
        ['found_crypto'] = 'You found a cryptostick on the floor',
        ['payout_deposit'] = '(+ $%{value} deposit)',
        ['picking_bag'] = 'Grabbing garbage bag..',
        ['talk'] = '[E] Talk to Garbage Man',
    },
    command = {
        ['clear_routes'] = 'Removes the garbage route of a player (admin only)',
        ['id_help'] = 'Player ID',
    },
    progress = {
        ['cancel_hint'] = '[X] Cancel',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
